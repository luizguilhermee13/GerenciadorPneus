import { obterVinculos,escopoSelecionado,chaveEscopo,podeConsultar } from "./escopos.js";
import { hojeOperacional } from "./estornosEscopo.js";

const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto=(v,max)=>typeof v==="string"&&!!v.trim()&&v.trim().length<=max;
const inteiro=v=>Number.isSafeInteger(v)&&v>0;
const lista=v=>Array.isArray(v)&&v.length>=1&&v.length<=500;
const objeto=v=>!!v&&typeof v==="object"&&!Array.isArray(v);
const fogo=v=>texto(v,100)&&v===v.trim();
const dataValida=v=>typeof v==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&Number.isFinite(Date.parse(v))
  &&new Date(v).toISOString().slice(0,10)===v&&v<=hojeOperacional();
function exigir(v){if(!v)throw Error("Dados da operação inválidos.");}
async function vinculo(cliente,chave,acao){
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
  return v;
}
const par=v=>({p_empresa:v.empresa,p_garagem_id:v.garagem_id});
async function executar(cliente,rpc,args){
  const {data,error}=await cliente.rpc(rpc,args);
  if(error)throw Error(["22023","23505"].includes(error.code)?"Dados indisponíveis ou desatualizados. Atualize a consulta.":"Operação não autorizada ou não confirmada.");
  return data;
}
async function gravar(cliente,rpc,args,esperado){
  const data=await executar(cliente,rpc,args);
  if(data!==esperado)throw Error("Resposta inesperada. Atualize a consulta.");
  return data;
}
// Transferência exige vínculo de operador em ambos os pares da mesma empresa.
export async function transferirPneuEscopo(cliente,chave,{id,destino,fogo:numero,motivo}={}){
  exigir(uuid(id)&&inteiro(destino)&&fogo(numero)&&texto(motivo,500));
  const vinculos=await obterVinculos(cliente);
  const origem=escopoSelecionado(vinculos,chave);
  if(!podeConsultar(origem,"operacao.registrar")||origem.garagem_id===destino
    ||!podeConsultar(escopoSelecionado(vinculos,chaveEscopo({empresa:origem.empresa,garagem_id:destino})),"operacao.registrar"))
    throw Error("Acesso não autorizado à origem ou ao destino.");
  return gravar(cliente,"transferir_pneu_escopo",{p_id:id,p_empresa:origem.empresa,p_origem:origem.garagem_id,p_destino:destino,p_fogo:numero,p_motivo:motivo.trim()},id);
}
export async function listarTransferenciasEscopo(cliente,chave,offset=0){
  exigir(Number.isSafeInteger(offset)&&offset>=0);
  const v=await vinculo(cliente,chave,"operacao.ler");
  const dados=await executar(cliente,"listar_transferencias_escopo",{...par(v),p_limite:200,p_offset:offset});
  if(!Array.isArray(dados)||dados.some(r=>r.empresa!==v.empresa||r.garagem_id!==v.garagem_id||!["entrada","saida"].includes(r.lado)))
    throw Error("Resposta de transferências inválida.");
  return dados;
}
export async function enviarColetaEscopo(cliente,chave,{id,reformadora,nota,data,linhas}={}){
  exigir(uuid(id)&&inteiro(reformadora)&&texto(nota,100)&&dataValida(data)&&lista(linhas));
  exigir(linhas.every(r=>objeto(r)&&Object.keys(r).length===2&&fogo(r.fogo)&&["REFORMA","CONSERTO"].includes(r.motivo))
    &&new Set(linhas.map(r=>r.fogo)).size===linhas.length);
  const v=await vinculo(cliente,chave,"operacao.registrar");
  return gravar(cliente,"enviar_coleta_escopo",{...par(v),p_id:id,p_reformadora:reformadora,p_nota:nota.trim(),p_data:data,p_linhas:linhas},id);
}
export async function retornarColetaEscopo(cliente,chave,{id,coleta,data,linhas}={}){
  exigir(uuid(id)&&uuid(coleta)&&dataValida(data)&&lista(linhas));
  exigir(linhas.every(r=>objeto(r)&&Object.keys(r).length===2&&uuid(r.id)&&typeof r.sulco==="number"&&Number.isFinite(r.sulco)
    &&r.sulco>=0&&r.sulco<=999.999&&/^\d+(\.\d{1,3})?$/.test(String(r.sulco)))
    &&new Set(linhas.map(r=>r.id)).size===linhas.length);
  const v=await vinculo(cliente,chave,"operacao.registrar");
  return gravar(cliente,"retornar_coleta_escopo",{...par(v),p_id:id,p_coleta:coleta,p_data:data,p_linhas:linhas},linhas.length);
}
export async function importarLoteEscopo(cliente,chave,{id,tipo,arquivo,linhas}={}){
  exigir(uuid(id)&&["pneus","carros","sulco","calibragem","notas"].includes(tipo)&&texto(arquivo,255)&&arquivo.length<=255&&lista(linhas));
  const v=await vinculo(cliente,chave,tipo==="notas"?"financeiro.registrar":"operacao.registrar");
  exigir(linhas.every(r=>objeto(r)&&r.empresa===v.empresa));
  // O banco valida campos por tipo e rejeita todo o lote se uma linha falhar.
  return gravar(cliente,"importar_lote_frota_escopo",{...par(v),p_id:id,p_tipo:tipo,p_arquivo:arquivo,p_linhas:linhas},id);
}
export async function reverterLoteEscopo(cliente,chave,{id,motivo}={}){
  exigir(uuid(id)&&texto(motivo,500));
  const v=await vinculo(cliente,chave,"operacao.ler");
  if(v.perfil!=="supervisor")throw Error("Acesso não autorizado.");
  // Somente cadastros novos e intocados, conforme a regra do servidor.
  return gravar(cliente,"reverter_lote_frota_escopo",{...par(v),p_id:id,p_motivo:motivo.trim()},id);
}
