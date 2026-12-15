import { validarPagina, consultarPagina } from "./consultasEscopo.js";
import { obterVinculos, escopoSelecionado, podeConsultar } from "./escopos.js";

const uuid = v => typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto = v => typeof v==="string" && !!v.trim() && v.trim().length<=500;
const numero = (v,max) => typeof v==="number" && Number.isFinite(v) && v>=0 && v<=max && /^\d+(\.\d{1,3})?$/.test(String(v));
export const estadosCorrecao = Object.freeze({pendente:"Pendente",aprovado:"Aprovado",rejeitado:"Rejeitado"});
export function validarValoresMedicao(tipo,dados) {
  if(!dados || typeof dados!=="object" || Array.isArray(dados)) throw Error("Valores inválidos.");
  if(tipo==="sulco" && Object.keys(dados).length===1 && numero(dados.mm,999.999)) return {mm:dados.mm};
  if(tipo==="calibragem" && Object.keys(dados).length===2 && numero(dados.antes,9999.999) && numero(dados.depois,9999.999) && dados.depois>0)
    return {antes:dados.antes,depois:dados.depois};
  throw Error("Valores de medição inválidos.");
}
export function validarPedidoCorrecao({id,evento,tipo,dados,motivo}={}) {
  if(!uuid(id)||!uuid(evento)||!texto(motivo)) throw Error("Informe a medição e o motivo.");
  return {id,evento,tipo,dados:validarValoresMedicao(tipo,dados),motivo:motivo.trim()};
}
export function validarDecisaoCorrecao({id,aprovar,justificativa}={}) {
  if(!uuid(id)||typeof aprovar!=="boolean"||!texto(justificativa))throw Error("Informe a justificativa da decisão.");
  return {id,aprovar,justificativa:justificativa.trim()};
}
async function autorizado(cliente,chave,acao) {
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
  return {v,args:{p_empresa:v.empresa,p_garagem_id:v.garagem_id}};
}
async function gravar(cliente,nome,args,id) {
  const {data,error}=await cliente.rpc(nome,args);
  if(error)throw Error(error.code==="22023"||error.code==="23505"?"Medição ou solicitação desatualizada. Atualize a fila.":"Operação não autorizada ou não confirmada.");
  if(data!==id)throw Error("Resposta inesperada. Atualize a fila.");
  return data;
}
export async function solicitarCorrecaoEscopo(cliente,chave,pedido) {
  const p=validarPedidoCorrecao(pedido);
  const {args}=await autorizado(cliente,chave,"operacao.registrar");
  return gravar(cliente,"solicitar_correcao_medicao_escopo",{...args,p_id:p.id,p_evento:p.evento,p_dados:p.dados,p_motivo:p.motivo},p.id);
}
export async function decidirCorrecaoEscopo(cliente,chave,pedido) {
  const p=validarDecisaoCorrecao(pedido);
  const {args}=await autorizado(cliente,chave,"operacao.aprovar_correcao");
  return gravar(cliente,"decidir_correcao_medicao_escopo",{...args,p_id:p.id,p_aprovar:p.aprovar,p_justificativa:p.justificativa},p.id);
}
// Leitura da fila e elegibilidade exclusivas do preview. A projeção dos
// valores efetivos usa a assinatura SQL candidata já ensaiada.
export async function consultarCorrecoesDemo(cliente,chave) {
  const {v,args}=await autorizado(cliente,chave,"operacao.ler");
  const [fila,medicoes]=await Promise.all([
    cliente.rpc("demo_listar_correcoes_medicao",args),
    cliente.rpc("medicoes_corrigidas_escopo",{...args,p_limite:200,p_offset:0}),
  ]);
  if(fila.error||medicoes.error||!Array.isArray(fila.data?.correcoes)||!Array.isArray(fila.data?.elegiveis)||!Array.isArray(medicoes.data))
    throw Error("Não foi possível consultar as medições.");
  return {...fila.data,medicoes:medicoes.data,perfil:v.perfil};
}

// Projeção real do histórico, sem dependência de endpoints exclusivos do demo.
export async function consultarMedicoesEscopo(cliente,chave,offset=0){
  if(!Number.isSafeInteger(offset)||offset<0)throw Error("Página inválida.");
  const {args}=await autorizado(cliente,chave,"operacao.ler");
  const {data,error}=await cliente.rpc("medicoes_corrigidas_escopo",{...args,p_limite:200,p_offset:offset});
  if(error||!Array.isArray(data))throw Error("Não foi possível consultar as medições.");
  return data;
}

export async function consultarCorrecoesEscopo(cliente,chave,{limite=100,offsetCorrecoes=0,offsetElegiveis=0,offsetMedicoes=0}={}){
  validarPagina(limite,[offsetCorrecoes,offsetElegiveis,offsetMedicoes]);
  const {v,args}=await autorizado(cliente,chave,"operacao.ler");
  const [correcoes,elegiveis,medicoes]=await Promise.all([
    consultarPagina(cliente,"listar_correcoes_medicao_escopo",args,limite,offsetCorrecoes),
    v.perfil==="operador"?consultarPagina(cliente,"listar_medicoes_elegiveis_escopo",args,limite,offsetElegiveis):Promise.resolve([]),
    consultarPagina(cliente,"medicoes_corrigidas_escopo",args,limite,offsetMedicoes,{validarPar:false}),
  ]);
  if(correcoes.some(r=>!uuid(r.id)||!uuid(r.evento_id)||!Object.hasOwn(estadosCorrecao,r.estado))||
    [...elegiveis,...medicoes].some(r=>!uuid(r.evento_id)||!["sulco","calibragem"].includes(r.tipo)))throw Error("Resposta de medições inválida.");
  return {perfil:v.perfil,correcoes,elegiveis,medicoes,limite,offsetCorrecoes,offsetElegiveis,offsetMedicoes};
}
