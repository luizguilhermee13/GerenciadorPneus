import { validarPagina, consultarPagina } from "./consultasEscopo.js";
import { lerCSV, lerArquivo, validarLinhas, esquemas } from "./importacao.js";
import { centavosItem, centavos } from "./valores.js";
import { posicoesFrota } from "./operacoesEscopo.js";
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

// Consultas paginadas por par; somente a API decide elegibilidade.
export async function consultarLogisticaEscopo(cliente,chave,modulo,{limite=20,offset=0,offsetPneus=0,offsetReformadoras=0}={}){
  validarPagina(limite,[offset,offsetPneus,offsetReformadoras]);
  exigir(["transferencias","reformadora","importacoes"].includes(modulo));
  const v=escopoSelecionado(await obterVinculos(cliente),chave);
  if(!podeConsultar(v,"operacao.ler")&&!(modulo==="importacoes"&&podeConsultar(v,"financeiro.ler")))throw Error("Acesso não autorizado.");
  const args=par(v),operador=v.perfil==="operador";
  const nome={transferencias:"listar_transferencias_escopo",reformadora:"listar_coletas_escopo",importacoes:"listar_importacoes_escopo"}[modulo];
  const [historico,pneus,opcoes]=await Promise.all([
    consultarPagina(cliente,nome,args,limite,offset),
    operador&&modulo!=="importacoes"?consultarPagina(cliente,"listar_pneus_logistica_escopo",{...args,p_transferencia:modulo==="transferencias"},limite,offsetPneus):[],
    modulo==="transferencias"&&operador?executar(cliente,"listar_destinos_transferencia_escopo",args):
    modulo==="reformadora"&&operador?consultarPagina(cliente,"listar_reformadoras_escopo",args,limite,offsetReformadoras):[],
  ]);
  if(!Array.isArray(opcoes)||opcoes.some(r=>!inteiro(modulo==="transferencias"?r.garagem_id:r.id)))throw Error("Opções indisponíveis.");
  return {perfil:v.perfil,empresa:v.empresa,historico,pneus,opcoes};
}
export async function consultarItensColetaEscopo(cliente,chave,coleta,{limite=20,offset=0}={}){
  exigir(uuid(coleta));validarPagina(limite,[offset]);
  const v=await vinculo(cliente,chave,"operacao.ler");
  const dados=await consultarPagina(cliente,"listar_itens_coleta_escopo",{...par(v),p_coleta:coleta},limite,offset);
  if(dados.some(r=>r.coleta_id!==coleta||!uuid(r.id)))throw Error("Itens indisponíveis.");
  return dados;
}
// Cabeçalhos estritos por contrato do candidato. Não inferir empresa/garagem.
const esquemasEscopo=Object.freeze({
 pneus:{...esquemas.pneus,extras:["dot","marca","medida","vida"]},
 carros:{...esquemas.carros,obrig:["empresa","prefixo"],extras:["tipo","ano"]},
 sulco:esquemas.sulco,
 calibragem:esquemas.calibragem,
 notas:{...esquemas.notas,obrig:esquemas.notas.obrig.filter(k=>k!=="garagem")},
});
export function tiposImportacaoEscopo(perfil){
 return perfil==="financeiro"?["notas"]:perfil==="operador"?["pneus","carros","sulco","calibragem"]:[];
}
export function cabecalhoImportacaoEscopo(tipo){
 exigir(Object.hasOwn(esquemasEscopo,tipo));
 const e=esquemasEscopo[tipo];
 return [...e.obrig,...e.extras].join(";");
}
export function prepararLinhasImportacaoEscopo(tipo,matriz,empresa,hoje=hojeOperacional()){
 exigir(Object.hasOwn(esquemasEscopo,tipo)&&typeof empresa==="string"&&Array.isArray(matriz));
 const e=esquemasEscopo[tipo], [header,...linhas]=matriz;
 const campos=[...e.obrig,...e.extras];
 const cab=header?.map(c=>typeof c==="string"?c.trim().toLowerCase():"")??[];
 exigir(cab.length>0&&new Set(cab).size===cab.length&&cab.every(c=>campos.includes(c))&&e.obrig.every(c=>cab.includes(c))&&lista(linhas)&&linhas.every(l=>Array.isArray(l)&&l.length<=cab.length));
 const mapa=Object.fromEntries(cab.map((c,i)=>[c,i]));
 return validarLinhas(tipo,linhas,mapa,hoje,e).map(({registro,erros})=>{
   if(registro.empresa!==empresa)erros.push("Empresa diferente do escopo.");
   if(tipo==="carros"&&registro.ano!==undefined&&(!/^\d{4}$/.test(registro.ano)||Number(registro.ano)<1900||Number(registro.ano)>2100))erros.push("Ano inválido.");
   if(["sulco","calibragem"].includes(tipo)&&!posicoesFrota.includes(registro.posicao))erros.push("Posição inválida.");
   if(tipo==="notas"){
     if(registro.emissao>hoje)erros.push("Emissão futura.");
     if(!(Number(registro.quantidade)>0)||!(Number(registro.unitario)>0))erros.push("Quantidade e valor unitário devem ser positivos.");
     if(!Number.isSafeInteger(centavos(registro.total))||centavosItem(registro.quantidade,registro.unitario)!==centavos(registro.total))erros.push("Total divergente do item.");
     for(const [campo,n] of [["quantidade",9],["unitario",10],["total",12]])if(String(registro[campo]??"").split(".")[0].length>n)erros.push(campo+": excede o limite.");
   }
   return {registro,erros};
 });
}
export function prepararCadastrosEscopo(tipo,texto,empresa){
 exigir(["pneus","carros"].includes(tipo)&&typeof texto==="string"&&texto.length<=3*1024*1024);
 const matriz=lerCSV(texto);
 exigir(matriz.slice(1).every(l=>l.length===matriz[0]?.length));
 return prepararLinhasImportacaoEscopo(tipo,matriz,empresa);
}
export function prepararCSVImportacaoEscopo(tipo,texto,empresa){
 exigir(typeof texto==="string"&&texto.length<=3*1024*1024);
 const matriz=lerCSV(texto);
 exigir(matriz.slice(1).every(l=>l.length===matriz[0]?.length));
 return prepararLinhasImportacaoEscopo(tipo,matriz,empresa);
}
export async function lerAbasImportacaoEscopo(arquivo){
 const abas=await lerArquivo(arquivo);
 exigir(Array.isArray(abas)&&abas.length>0&&abas.length<=30);
 return abas;
}
