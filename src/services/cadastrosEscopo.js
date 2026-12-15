import {obterVinculos,escopoSelecionado,podeConsultar} from "./escopos.js";
import {consultarPagina,validarPagina} from "./consultasEscopo.js";
import {importarLoteEscopo} from "./logisticaEscopo.js";
const exigir=(ok,msg="Dados inválidos.")=>{if(!ok)throw Error(msg);};
const texto=(v,n)=>typeof v==="string"&&v.trim().length<=n;
const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
async function autorizar(cliente,chave,acao){
 const v=escopoSelecionado(await obterVinculos(cliente),chave);
 exigir(podeConsultar(v,acao),"Acesso não autorizado.");
 return v;
}
const par=v=>({p_empresa:v.empresa,p_garagem_id:v.garagem_id});
export async function consultarCadastrosEscopo(cliente,chave,tipo,{busca="",limite=20,offset=0}={}){
 exigir(["pneus","carros"].includes(tipo)&&texto(busca,100));validarPagina(limite,[offset]);
 const v=await autorizar(cliente,chave,"operacao.ler");
 const registros=await consultarPagina(cliente,tipo==="pneus"?"listar_cadastros_pneus_escopo":"listar_cadastros_carros_escopo",{...par(v),p_busca:busca.trim()},limite,offset);
 exigir(registros.every(r=>typeof r.id==="string"&&/^[a-f0-9]{32}$/.test(r.revisao)),"Resposta inválida.");
 return {perfil:v.perfil,registros};
}
export async function cadastrarIndividualEscopo(cliente,chave,{id,tipo,identificador,marca="",dot="0000",medida="",vida="",tipoVeiculo="",ano=""}={}){
 exigir(uuid(id)&&["pneus","carros"].includes(tipo)&&texto(identificador,100)&&identificador.trim()&&texto(marca,100)&&texto(medida,100)&&texto(vida,100)&&texto(tipoVeiculo,100));
 exigir(tipo==="pneus"?/^\d{4}$/.test(dot):ano===""||/^\d{4}$/.test(ano)&&Number(ano)>=1900&&Number(ano)<=2100);
 const v=await autorizar(cliente,chave,"operacao.registrar");
 const linha=tipo==="pneus"?{empresa:v.empresa,fogo:identificador.trim(),marca:marca.trim(),dot,medida:medida.trim(),vida:vida.trim()}:{empresa:v.empresa,prefixo:identificador.trim(),tipo:tipoVeiculo.trim(),...(ano?{ano}:{})};
 return importarLoteEscopo(cliente,chave,{id,tipo,arquivo:"Cadastro individual",linhas:[linha]});
}
export async function editarCadastroEscopo(cliente,chave,{id,tipo,alvo,revisao,motivo,marca="",dot="0000",tipoVeiculo="",ano=""}={}){
 exigir(uuid(id)&&["pneus","carros"].includes(tipo)&&typeof alvo==="string"&&alvo&&/^[a-f0-9]{32}$/.test(revisao)&&texto(motivo,500)&&motivo.trim());
 exigir(tipo==="pneus"?texto(marca,100)&&/^\d{4}$/.test(dot):texto(tipoVeiculo,100)&&(ano===""||/^\d{4}$/.test(ano)&&Number(ano)>=1900&&Number(ano)<=2100));
 const v=await autorizar(cliente,chave,"operacao.registrar");
 const dados=tipo==="pneus"?{marca:marca.trim(),dot}:{tipo:tipoVeiculo.trim(),ano:ano?Number(ano):null};
 const {data,error}=await cliente.rpc("editar_cadastro_frota_escopo",{...par(v),p_id:id,p_tipo:tipo,p_alvo:alvo,p_revisao:revisao,p_dados:dados,p_motivo:motivo.trim()});
 if(error||data!==id)throw Error("Edição não confirmada. Confira o cadastro, as permissões e a revisão antes de reenviar.");
 return data;
}
