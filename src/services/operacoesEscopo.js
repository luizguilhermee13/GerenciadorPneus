import {obterVinculos,escopoSelecionado,podeConsultar} from "./escopos.js";
import {consultarPagina,validarPagina} from "./consultasEscopo.js";
export const posicoesFrota=Object.freeze(["DD","DE","TDE","TDI","TEE","TEI"]);
const uuid=v=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
const texto=(v,n)=>typeof v==="string"&&v.trim().length>0&&v.trim().length<=n;
const decimal=v=>typeof v==="number"&&Number.isFinite(v)&&v>=0;
async function autorizar(cliente,chave,acao){
 const v=escopoSelecionado(await obterVinculos(cliente),chave);
 if(!podeConsultar(v,acao))throw Error("Acesso não autorizado.");
 return {v,args:{p_empresa:v.empresa,p_garagem_id:v.garagem_id}};
}
export async function consultarOperacoesEscopo(cliente,chave,{limite=20,offsetMontagens=0,offsetPneus=0,offsetVeiculos=0,offsetLocais=0}={}){
 validarPagina(limite,[offsetMontagens,offsetPneus,offsetVeiculos,offsetLocais]);
 const {v,args}=await autorizar(cliente,chave,"operacao.ler");
 const op=v.perfil==="operador";
 const [montagens,pneus,veiculos,locais]=await Promise.all([
  consultarPagina(cliente,"listar_montagens_escopo",args,limite,offsetMontagens),
  op?consultarPagina(cliente,"listar_pneus_logistica_escopo",{...args,p_transferencia:true},limite,offsetPneus):[],
  op?consultarPagina(cliente,"listar_veiculos_escopo",args,limite,offsetVeiculos):[],
  op?consultarPagina(cliente,"listar_locais_retirada_escopo",args,limite,offsetLocais):[],
 ]);
 if(montagens.some(r=>!uuid(r.carro_id)||!posicoesFrota.includes(r.posicao)||!texto(r.fogo,100))||
 pneus.some(r=>!texto(r.fogo,100))||veiculos.some(r=>!uuid(r.id))||locais.some(r=>!texto(r.nome,200)))throw Error("Resposta operacional inválida.");
 return {perfil:v.perfil,montagens,pneus,veiculos,locais};
}
export async function registrarOperacaoEscopo(cliente,chave,{tipo,fogo,carro,posicao,dados,observacao=""}={}){
 if(!["instalacao","retirada","sulco","calibragem","core"].includes(tipo)||!texto(fogo,100)||
 !uuid(carro)||!posicoesFrota.includes(posicao)||!dados||typeof dados!=="object"||Array.isArray(dados)||
 typeof observacao!=="string"||observacao.trim().length>500)throw Error("Dados inválidos.");
 const campos=Object.keys(dados).sort().join(",");
 const valido=tipo==="instalacao"?campos==="":tipo==="retirada"?campos==="destino"&&texto(dados.destino,200):
 tipo==="sulco"?["mm","km,mm"].includes(campos)&&decimal(dados.mm)&&(!Object.hasOwn(dados,"km")||decimal(dados.km)):
 tipo==="calibragem"?campos==="antes,depois"&&decimal(dados.antes)&&decimal(dados.depois)&&dados.depois>0:
 campos==="core"&&typeof dados.core==="boolean";
 if(!valido)throw Error("Dados da operação inválidos.");
 const {args}=await autorizar(cliente,chave,"operacao.registrar");
 // Contrato atual não recebe identificador idempotente. Não repetir
 // automaticamente quando o resultado da gravação for desconhecido.
 const {data,error}=await cliente.rpc("registrar_operacao_pneu_escopo",{...args,p_tipo:tipo,p_fogo:fogo,p_carro:carro,p_posicao:posicao,p_dados:dados,p_observacao:observacao.trim()});
 if(error||!uuid(data))throw Error("Operação não confirmada. Recarregue a montagem e confira o histórico antes de tentar novamente.");
 return data;
}
