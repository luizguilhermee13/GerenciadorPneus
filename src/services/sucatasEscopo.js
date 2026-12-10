import { obterVinculos, escopoSelecionado, podeConsultar } from "./escopos.js";

const uuid = v => typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
export const estadosSucata = Object.freeze({analise:"Em análise",baixa_pendente:"Aguardando baixa",baixado:"Baixado",rejeitado:"Rejeitado",cancelado:"Cancelado"});
export const acoesSucata = Object.freeze({analise:"Solicitar análise",aprovar:"Aprovar",rejeitar:"Rejeitar",cancelar:"Cancelar ficha",baixar:"Confirmar baixa"});
export function acoesFicha(perfil, usuario, ficha) {
  if (!ficha || !usuario) return [];
  if (perfil === "supervisor" && ficha.criado_por !== usuario) {
    if (ficha.estado === "analise") return ["aprovar","rejeitar"];
    if (ficha.estado === "baixa_pendente") return ["rejeitar"];
  }
  if (perfil === "operador") {
    if (ficha.estado === "analise" && ficha.criado_por === usuario) return ["cancelar"];
    if (ficha.estado === "baixa_pendente" && ficha.aprovado_por && ficha.aprovado_por !== usuario && ficha.aprovado_por !== ficha.criado_por) return ["baixar"];
  }
  return [];
}
export function validarDecisaoSucata({id,fogo,acao,ficha=null,motivo=null,observacao}={}) {
  if (!uuid(id) || typeof fogo !== "string" || !fogo.trim() || fogo.trim()!==fogo || fogo.length>100
    || !Object.hasOwn(acoesSucata,acao) || (acao==="analise" ? ficha!==null : !uuid(ficha))
    || (acao==="aprovar" ? typeof motivo!=="string" || !motivo.trim() || motivo.length>30 : motivo!==null)
    || typeof observacao!=="string" || !observacao.trim() || observacao.trim().length>500)
    throw Error("Informe os dados e a justificativa da ação.");
  return {id,fogo,acao,ficha,motivo,observacao:observacao.trim()};
}
export async function decidirSucataEscopo(cliente,chave,pedido) {
  const p=validarDecisaoSucata(pedido);
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  const acao=["aprovar","rejeitar"].includes(p.acao) ? "sucata.aprovar" : "sucata.solicitar";
  if (!podeConsultar(v,acao)) throw Error("Acesso não autorizado.");
  const {data,error}=await cliente.rpc("registrar_sucata_pneu_decisao_escopo",{
    p_id:p.id,p_empresa:v.empresa,p_garagem_id:v.garagem_id,p_fogo:p.fogo,p_acao:p.acao,
    p_motivo:p.motivo,p_observacao:p.observacao,p_ficha:p.ficha,
  });
  if(error) throw Error(error.code==="22023" ? "Ficha ou dados indisponíveis. Atualize a fila." : "Operação não autorizada ou não confirmada.");
  if(!uuid(data) || (p.ficha!==null && data!==p.ficha)) throw Error("Resposta inesperada. Atualize a fila.");
  return data;
}
// Exclusivo ao simulador: a consulta real precisará de RPC/projeção RLS por par.
// Não reutilizar este nome de RPC em produção.
export async function consultarSucatasDemo(cliente,chave) {
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,"operacao.ler")) throw Error("Acesso não autorizado.");
  const {data,error}=await cliente.rpc("demo_listar_sucatas",{p_empresa:v.empresa,p_garagem_id:v.garagem_id});
  if(error || !data || !Array.isArray(data.fichas) || !Array.isArray(data.elegiveis) || !Array.isArray(data.motivos))
    throw Error("Não foi possível consultar a fila.");
  return {...data,perfil:v.perfil};
}
