import { validarPagina, consultarPagina } from "./consultasEscopo.js";
import { obterVinculos, escopoSelecionado, podeConsultar } from "./escopos.js";

const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto=v=>typeof v==="string"&&!!v.trim()&&v.trim().length<=500;
export function validarPedidoEstorno({id,pagamento,motivo}={}){
  if(!uuid(id)||!uuid(pagamento)||!texto(motivo))throw Error("Informe o pagamento e o motivo.");
  return {id,pagamento,motivo:motivo.trim()};
}
export function validarDecisaoEstorno({id,aprovar,justificativa}={}){
  if(!uuid(id)||typeof aprovar!=="boolean"||!texto(justificativa))throw Error("Informe decisão e justificativa.");
  return {id,aprovar,justificativa:justificativa.trim()};
}
export const hojeOperacional=()=>new Intl.DateTimeFormat("sv-SE",{dateStyle:"short",timeZone:"America/Sao_Paulo"}).format(new Date());
export function validarPagamentoDemo({id,parcela,data}={}){
  if(!uuid(id)||!uuid(parcela)||typeof data!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(data)||!Number.isFinite(Date.parse(data))
    ||new Date(data).toISOString().slice(0,10)!==data||data>hojeOperacional())throw Error("Informe parcela e data válida.");
  return {id,parcela,data};
}
async function autorizar(cliente,chave,acao){
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
  return {p_empresa:v.empresa,p_garagem_id:v.garagem_id};
}
async function gravar(cliente,nome,args,esperado){
  const {data,error}=await cliente.rpc(nome,args);
  if(error)throw Error(["22023","23505"].includes(error.code)?"Pagamento ou solicitação indisponível. Atualize a fila.":"Operação não autorizada ou não confirmada.");
  if(data!==esperado)throw Error("Resposta inesperada. Atualize a fila.");
  return data;
}
export async function solicitarEstornoEscopo(cliente,chave,pedido){
  const p=validarPedidoEstorno(pedido),args=await autorizar(cliente,chave,"financeiro.registrar");
  return gravar(cliente,"solicitar_estorno_financeiro_escopo",{...args,p_id:p.id,p_pagamento:p.pagamento,p_motivo:p.motivo},p.id);
}
export async function decidirEstornoEscopo(cliente,chave,pedido){
  const p=validarDecisaoEstorno(pedido),args=await autorizar(cliente,chave,"financeiro.registrar");
  return gravar(cliente,"decidir_estorno_financeiro_escopo",{...args,p_id:p.id,p_aprovar:p.aprovar,p_justificativa:p.justificativa},p.id);
}
export async function pagarParcelaEscopo(cliente,chave,pedido){
  const p=validarPagamentoDemo(pedido),args=await autorizar(cliente,chave,"financeiro.registrar");
  return gravar(cliente,"pagar_parcela_pneu_escopo",{...args,p_id:p.id,p_parcela:p.parcela,p_data:p.data},p.parcela);
}
// Fila e parcelas são projeções fictícias exclusivas do preview.
export async function consultarEstornosDemo(cliente,chave){
  const args=await autorizar(cliente,chave,"financeiro.ler");
  const [fila,pagos,resumo]=await Promise.all([cliente.rpc("demo_contexto_estornos",args),
    cliente.rpc("listar_pagamentos_ativos_escopo",{...args,p_limite:200,p_offset:0}),cliente.rpc("resumo_financeiro_escopo",args)]);
  if(fila.error||pagos.error||resumo.error||!Array.isArray(fila.data?.estornos)||!Array.isArray(fila.data?.parcelas)||!Array.isArray(pagos.data)
    ||!Number.isFinite(resumo.data?.aberto)||!Number.isFinite(resumo.data?.mes))throw Error("Não foi possível consultar os estornos.");
  return {...fila.data,pagamentos:pagos.data,resumo:resumo.data};
}

export async function consultarEstornosEscopo(cliente,chave,{limite=100,offsetEstornos=0,offsetPagamentos=0,offsetParcelas=0}={}){
  validarPagina(limite,[offsetEstornos,offsetPagamentos,offsetParcelas]);
  const args=await autorizar(cliente,chave,"financeiro.ler");
  const [estornos,pagamentos,parcelas,resumo]=await Promise.all([
    consultarPagina(cliente,"listar_estornos_escopo",args,limite,offsetEstornos),
    consultarPagina(cliente,"listar_pagamentos_ativos_escopo",args,limite,offsetPagamentos,{validarPar:false}),
    consultarPagina(cliente,"listar_parcelas_abertas_escopo",args,limite,offsetParcelas),
    cliente.rpc("resumo_financeiro_escopo",args),
  ]);
  if(resumo.error||!Number.isFinite(resumo.data?.mes)||!Number.isFinite(resumo.data?.aberto)
    ||estornos.some(r=>!uuid(r.id)||!["pendente","aprovado","rejeitado"].includes(r.estado)||!Number.isFinite(r.antes?.valor))
    ||pagamentos.some(r=>!uuid(r.pagamento_id)||!uuid(r.parcela_id)||!Number.isFinite(r.valor))
    ||parcelas.some(r=>!uuid(r.id)||r.pago_em!==null||!Number.isFinite(r.valor)))throw Error("Resposta financeira inválida.");
  return {estornos,pagamentos,parcelas,resumo:resumo.data,limite,offsetEstornos,offsetPagamentos,offsetParcelas};
}
