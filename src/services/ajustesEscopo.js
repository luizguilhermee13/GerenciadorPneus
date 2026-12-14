import { validarPagina, consultarPagina } from "./consultasEscopo.js";
import { obterVinculos, escopoSelecionado, podeConsultar } from "./escopos.js";

const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto=v=>typeof v==="string"&&!!v.trim()&&v.trim().length<=500;
export function validarPedidoAjuste({id,conferencia,fogo,origem,destino,motivo}={}){
  if(!uuid(id)||!uuid(conferencia)||![fogo,origem,destino,motivo].every(texto)||origem===destino)
    throw Error("Informe conferência, pneu, locais distintos e motivo.");
  return {id,conferencia,fogo,origem,destino,motivo:motivo.trim()};
}
export function validarDecisaoAjuste({id,aprovar,justificativa}={}){
  if(!uuid(id)||typeof aprovar!=="boolean"||!texto(justificativa))throw Error("Informe a decisão e a justificativa.");
  return {id,aprovar,justificativa:justificativa.trim()};
}
async function autorizar(cliente,chave,acao){
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
  return {v,args:{p_empresa:v.empresa,p_garagem_id:v.garagem_id}};
}
async function gravar(cliente,nome,args,id){
  const {data,error}=await cliente.rpc(nome,args);
  if(error)throw Error(["22023","23505"].includes(error.code)?"Ajuste indisponível ou saldo desatualizado. Atualize a conferência.":"Operação não autorizada ou não confirmada.");
  if(data!==id)throw Error("Resposta inesperada. Atualize a fila.");
  return data;
}
export async function solicitarAjusteEscopo(cliente,chave,pedido){
  const p=validarPedidoAjuste(pedido);
  const {args}=await autorizar(cliente,chave,"estoque.solicitar_ajuste");
  return gravar(cliente,"solicitar_ajuste_estoque_escopo",{...args,p_id:p.id,p_conferencia:p.conferencia,p_fogo:p.fogo,p_origem:p.origem,p_destino:p.destino,p_motivo:p.motivo},p.id);
}
export async function decidirAjusteEscopo(cliente,chave,pedido){
  const p=validarDecisaoAjuste(pedido);
  const {args}=await autorizar(cliente,chave,"estoque.aprovar_ajuste");
  return gravar(cliente,"decidir_ajuste_estoque_escopo",{...args,p_id:p.id,p_aprovar:p.aprovar,p_justificativa:p.justificativa},p.id);
}
// Contexto de conferências/elegibilidade exclusivo do simulador. A lista e
// as gravações usam as assinaturas candidatas de produção, sem ativá-las.
export async function consultarAjustesDemo(cliente,chave){
  const {v,args}=await autorizar(cliente,chave,"operacao.ler");
  if(!["operador","supervisor"].includes(v.perfil))throw Error("Acesso não autorizado.");
  const [fila,contexto]=await Promise.all([cliente.rpc("listar_ajustes_estoque_escopo",args),cliente.rpc("demo_contexto_ajustes",args)]);
  if(fila.error||contexto.error||!Array.isArray(fila.data)||!Array.isArray(contexto.data?.conferencias)||!Array.isArray(contexto.data?.elegiveis))
    throw Error("Não foi possível consultar a fila.");
  return {perfil:v.perfil,ajustes:fila.data,...contexto.data};
}

// Fila real com RLS: operador vê solicitações próprias, supervisor vê seu par.
export async function listarAjustesEscopo(cliente,chave){
  const {v,args}=await autorizar(cliente,chave,"operacao.ler");
  if(!["operador","supervisor"].includes(v.perfil))throw Error("Acesso não autorizado.");
  const {data,error}=await cliente.rpc("listar_ajustes_estoque_escopo",args);
  if(error||!Array.isArray(data))throw Error("Não foi possível consultar a fila.");
  return data;
}

export async function consultarAjustesEscopo(cliente,chave,{limite=100,offsetAjustes=0,offsetConferencias=0}={}){
  validarPagina(limite,[offsetAjustes,offsetConferencias]);
  const {v,args}=await autorizar(cliente,chave,"operacao.ler");
  if(!["operador","supervisor"].includes(v.perfil))throw Error("Acesso não autorizado.");
  const [ajustes,conferencias]=await Promise.all([
    consultarPagina(cliente,"listar_ajustes_resumidos_escopo",args,limite,offsetAjustes),
    consultarPagina(cliente,"listar_conferencias_ajuste_escopo",args,limite,offsetConferencias),
  ]);
  if(ajustes.some(r=>!uuid(r.id)||!["pendente","aprovado","rejeitado"].includes(r.estado))
    ||conferencias.some(r=>!uuid(r.id)||typeof r.atualizada!=="boolean"))throw Error("Resposta de estoque inválida.");
  return {perfil:v.perfil,ajustes,conferencias,limite,offsetAjustes,offsetConferencias};
}
export async function consultarAjustesElegiveisEscopo(cliente,chave,conferencia,{limite=100,offset=0}={}){
  validarPagina(limite,[offset]);
  if(!uuid(conferencia))throw Error("Conferência inválida.");
  const {args}=await autorizar(cliente,chave,"estoque.solicitar_ajuste");
  const dados=await consultarPagina(cliente,"listar_ajustes_elegiveis_escopo",{...args,p_conferencia:conferencia},limite,offset);
  if(dados.some(r=>r.conferencia!==conferencia||typeof r.fogo!=="string"||typeof r.origem!=="string"||typeof r.destino!=="string"||r.origem===r.destino))
    throw Error("Resposta de elegibilidade inválida.");
  return dados;
}
