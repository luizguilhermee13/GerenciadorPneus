import { obterVinculos, escopoSelecionado, podeConsultar } from "./escopos.js";
import { validarPagina, consultarPagina } from "./consultasEscopo.js";
const configs=Object.freeze({
 pneus:["operacao.ler","relatorio_pneus_escopo"],
 veiculos:["operacao.ler","listar_veiculos_escopo"],
 eventos:["operacao.ler","relatorio_eventos_escopo"],
 custos:["financeiro.ler","relatorio_custos_escopo"],
 parcelas:["financeiro.ler","relatorio_parcelas_escopo"],
 usuarios:["acessos.ler","listar_usuarios_frota_escopo"],
 auditoria:["auditoria.ler","consultar_auditoria_frota_escopo"],
 indicadores:["operacao.ler","indicadores_frota_escopo"],
 financeiro:["financeiro.ler","resumo_financeiro_escopo"],
});
const dataValida=v=>typeof v==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&Number.isFinite(Date.parse(v))&&new Date(v).toISOString().slice(0,10)===v;
export async function consultarPainelEscopo(cliente,chave,modulo,{limite=20,offset=0,inicio="",fim=""}={}){
 validarPagina(limite,[offset]);
 if(!Object.hasOwn(configs,modulo))throw Error("Módulo indisponível.");
 const [acao,rpc]=configs[modulo],v=escopoSelecionado(await obterVinculos(cliente),chave);
 if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
 const args={p_empresa:v.empresa,p_garagem_id:v.garagem_id};
 if(["eventos","custos","parcelas"].includes(modulo)){
   if((inicio&&!dataValida(inicio))||(fim&&!dataValida(fim))||(inicio&&fim&&inicio>fim))throw Error("Período inválido.");
   Object.assign(args,{p_inicio:inicio||null,p_fim:fim||null});
 }
 if(["indicadores","financeiro"].includes(modulo)){
   const {data,error}=await cliente.rpc(rpc,args);
   const campos=modulo==="indicadores"?["pneus","estoque","sucatas","reformadora","veiculos","montados"]:["mes","aberto"];
   if(error||!data||campos.some(k=>!Number.isFinite(data[k])||data[k]<0))throw Error("Indicadores indisponíveis.");
   return data;
 }
 return consultarPagina(cliente,rpc,args,limite,offset,{validarPar:modulo!=="usuarios"});
}
