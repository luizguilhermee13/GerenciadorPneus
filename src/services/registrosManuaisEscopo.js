import {obterVinculos,escopoSelecionado,podeConsultar} from "./escopos.js";
import {consultarPagina,validarPagina} from "./consultasEscopo.js";
import {centavosItem,centavos,hoje} from "./valores.js";
const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto=(v,n)=>typeof v==="string"&&v.trim().length>0&&v.trim().length<=n;
const inteiro=v=>Number.isSafeInteger(v)&&v>=0&&v<=2147483647;
const data=v=>typeof v==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&Number.isFinite(Date.parse(v))&&new Date(v).toISOString().slice(0,10)===v;
const positivo=(v,inteiros,decimais)=>typeof v==="string"&&new RegExp("^\\d{1,"+inteiros+"}(?:\\.\\d{1,"+decimais+"})?$").test(v)&&Number(v)>0;
const exigir=(ok,msg="Dados inválidos.")=>{if(!ok)throw Error(msg);};
async function autorizar(cliente,chave,acao){
 const v=escopoSelecionado(await obterVinculos(cliente),chave);
 exigir(podeConsultar(v,acao),"Acesso não autorizado.");
 return {v,args:{p_empresa:v.empresa,p_garagem_id:v.garagem_id}};
}
async function gravar(cliente,nome,args,id){
 const {data,error}=await cliente.rpc(nome,args);
 if(error||data!==id)throw Error("Registro não confirmado. Confira os dados, o saldo e o histórico antes de reenviar.");
 return data;
}
export async function consultarConferenciasEscopo(cliente,chave,{limite=20,offset=0,offsetLocais=0}={}){
 validarPagina(limite,[offset,offsetLocais]);
 const {v,args}=await autorizar(cliente,chave,"operacao.ler");
 exigir(["operador","supervisor"].includes(v.perfil),"Acesso não autorizado.");
 const [historico,locais]=await Promise.all([
  consultarPagina(cliente,"listar_conferencias_ajuste_escopo",args,limite,offset),
  v.perfil==="operador"?consultarPagina(cliente,"listar_locais_retirada_escopo",args,limite,offsetLocais):[],
 ]);
 return {perfil:v.perfil,historico,locais};
}
export async function estimarConferenciaEscopo(cliente,chave,local,medida){
 exigir(texto(local,255)&&texto(medida,100));
 const {args}=await autorizar(cliente,chave,"operacao.registrar");
 const {data,error}=await cliente.rpc("estimar_estoque_escopo",{...args,p_local:local,p_medida:medida.trim()});
 exigir(!error&&Array.isArray(data)&&data.length>=1&&data.length<=501&&data.every(r=>texto(r.categoria,255)&&inteiro(r.sistema))&&new Set(data.map(r=>r.categoria)).size===data.length,"Saldo indisponível.");
 return data;
}
export async function registrarConferenciaEscopo(cliente,chave,{id,local,medida,observacao="",linhas}={}){
 exigir(uuid(id)&&texto(local,255)&&texto(medida,100)&&typeof observacao==="string"&&observacao.length<=1000&&Array.isArray(linhas)&&linhas.length>=1&&linhas.length<=501);
 exigir(linhas.every(r=>texto(r.categoria,255)&&inteiro(r.sistema)&&inteiro(r.fisico)&&typeof r.justificativa==="string"&&r.justificativa.length<=500)&&new Set(linhas.map(r=>r.categoria)).size===linhas.length);
 const {args}=await autorizar(cliente,chave,"operacao.registrar");
 return gravar(cliente,"registrar_conferencia_estoque_escopo",{...args,p_id:id,p_local:local,p_medida:medida.trim(),p_observacao:observacao,p_linhas:linhas},id);
}
export async function consultarCatalogosNotaEscopo(cliente,chave,{limite=20,offsetFornecedores=0,offsetCategorias=0}={}){
 validarPagina(limite,[offsetFornecedores,offsetCategorias]);
 const {args}=await autorizar(cliente,chave,"financeiro.registrar");
 const [fornecedores,categorias]=await Promise.all([
  consultarPagina(cliente,"listar_catalogo_financeiro_escopo",{...args,p_tipo:"fornecedor"},limite,offsetFornecedores),
  consultarPagina(cliente,"listar_catalogo_financeiro_escopo",{...args,p_tipo:"categoria"},limite,offsetCategorias)
 ]);
 exigir([...fornecedores,...categorias].every(r=>uuid(r.id)&&texto(r.nome,500)),"Catálogo indisponível.");
 return {fornecedores,categorias};
}
// Valores em centavos, sem somar floats de moeda. O servidor revalida tudo.
export function validarNotaManual({numero,serie="",emissao,fornecedor,condicao,observacao="",total,itens,parcelas,coleta=null}={},dia=hoje()){
 exigir(texto(numero,100)&&typeof serie==="string"&&serie.length<=30&&data(emissao)&&emissao<=dia&&uuid(fornecedor)&&texto(condicao,100)&&typeof observacao==="string"&&observacao.length<=1000&&positivo(total,12,2),"Dados da nota inválidos.");
 exigir(Array.isArray(itens)&&itens.length>=1&&itens.length<=500&&Array.isArray(parcelas)&&parcelas.length>=1&&parcelas.length<=120,"Informe itens e parcelas.");
 exigir(itens.every(i=>uuid(i.categoria)&&texto(i.descricao,500)&&positivo(i.quantidade,9,3)&&positivo(i.unitario,10,4)),"Item inválido.");
 exigir(parcelas.every(p=>data(p.vencimento)&&p.vencimento>=emissao&&positivo(p.valor,12,2)),"Parcela inválida.");
 exigir(coleta===null||uuid(coleta),"Coleta inválida.");
 exigir(itens.every(i=>i.coletaItem==null||uuid(coleta)&&uuid(i.coletaItem)&&Number(i.quantidade)===1),"Item de coleta inválido.");
 const individuais=itens.filter(i=>i.coletaItem).map(i=>i.coletaItem);
 exigir(new Set(individuais).size===individuais.length,"Item de coleta repetido.");
 const totalCent=centavos(total),somados=itens.map(i=>centavosItem(i.quantidade,i.unitario)),valores=parcelas.map(p=>centavos(p.valor));
 exigir(Number.isSafeInteger(totalCent)&&somados.every(n=>Number.isSafeInteger(n)&&n>0)&&valores.every(n=>Number.isSafeInteger(n)&&n>0)&&somados.reduce((a,b)=>a+b,0)===totalCent&&valores.reduce((a,b)=>a+b,0)===totalCent,"Total da nota, itens e parcelas devem coincidir.");
 return {nota:{numero:numero.trim(),serie:serie.trim(),emissao,fornecedor_id:fornecedor,condicao:condicao.trim(),observacao,total:Number(total),...(coleta?{coleta_id:coleta}:{})},itens:itens.map(i=>({categoria_id:i.categoria,descricao:i.descricao.trim(),quantidade:Number(i.quantidade),unitario:Number(i.unitario),...(i.coletaItem?{coleta_item_id:i.coletaItem}:{})})),parcelas:parcelas.map((p,i)=>({ordem:i+1,vencimento:p.vencimento,valor:Number(p.valor)}))};
}
export async function registrarNotaManualEscopo(cliente,chave,{id,...pedido}={}){
 exigir(uuid(id));
 const p=validarNotaManual(pedido);
 const {args}=await autorizar(cliente,chave,"financeiro.registrar");
 return gravar(cliente,"registrar_nota_pneu_escopo",{...args,p_id:id,p_nota:p.nota,p_itens:p.itens,p_parcelas:p.parcelas},id);
}

export async function consultarCobrancasColetaEscopo(cliente,chave,{modo="individual",limite=20,offset=0}={}){
 validarPagina(limite,[offset]);exigir(["individual","consolidada"].includes(modo));
 const {args}=await autorizar(cliente,chave,"financeiro.registrar");
 const linhas=await consultarPagina(cliente,"listar_cobrancas_coleta_escopo",{...args,p_modo:modo},limite,offset);
 exigir(linhas.every(r=>uuid(r.coleta_id)&&uuid(r.fornecedor_id)&&uuid(r.categoria_id)&&["recapagem","conserto"].includes(r.grupo)&&Number.isSafeInteger(r.quantidade)&&r.quantidade>0&&(modo==="individual"?uuid(r.item_id)&&r.quantidade===1:r.item_id===null)),"Candidatos indisponíveis.");
 return linhas;
}
