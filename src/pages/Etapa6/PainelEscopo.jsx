import {useEffect,useState} from "react";
import {consultarPainelEscopo} from "../../services/painelEscopo.js";
import GestaoVinculos from "./GestaoVinculos.jsx";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";
const nomes={administrador:"Administrador",operador:"Operador",supervisor:"Supervisor",consulta:"Consulta",financeiro:"Financeiro"};
const nomePerfil=p=>nomes[p]??"Sem perfil";
const nomeUsuario=id=>id;
const moeda=v=>Number(v).toLocaleString("pt-BR",{style:"currency",currency:"BRL"});
const titulos={pneus:"Pneus no escopo",veiculos:"Veículos no escopo",eventos:"Relatório de operações",custos:"Relatório de custos",parcelas:"Relatório de parcelas",usuarios:"Usuários e vínculos",auditoria:"Auditoria",indicadores:"Indicadores da frota",financeiro:"Resumo financeiro"};
const colunas={
 pneus:[["Fogo","fogo"],["Vida","vida"],["Posição","posicao"],["Localização","localizacao"],["Sulco (mm)","sulco"],["Situação","situacao"]],
 veiculos:[["Prefixo","prefixo"],["Tipo","tipo"],["Ano","ano"],["Situação","status"],["Pneus montados","montados"]],
 eventos:[["Fogo","fogo"],["Operação","tipo"],["Posição","posicao"],["Data","ocorrido_em"]],
 custos:[["Nota","numero"],["Fornecedor","fornecedor"],["Categoria","categoria"],["Descrição","descricao"],["Total","total"]],
 parcelas:[["Nota","numero"],["Fornecedor","fornecedor"],["Vencimento","vencimento"],["Pagamento","pago_em"],["Valor","valor"]],
 auditoria:[["Data","ocorrido_em"],["Módulo","modulo"],["Ação","acao"],["Responsável","responsavel"]],
};
const indicadores={pneus:"Total de pneus",estoque:"Estoque padrão",sucatas:"Sucatas",reformadora:"Na reformadora",veiculos:"Veículos",montados:"Montados",mes:"Lançamentos do mês",aberto:"Parcelas em aberto"};
function valor(r,k){if(k==="total"||k==="valor")return moeda(r[k]);if(k==="ocorrido_em")return new Date(r[k]).toLocaleString("pt-BR");return r[k]??(k==="responsavel"?r.origem_responsavel:"—");}
export default function PainelEscopo({cliente,chave,usuario,modulo,limite=20}){
 const [resultado,setResultado]=useState(null),[offset,setOffset]=useState(0),[versao,setVersao]=useState(0),[mensagem,setMensagem]=useState("");
 const [inicio,setInicio]=useState(""),[fim,setFim]=useState(""),[filtros,setFiltros]=useState({inicio:"",fim:""});
 function recarregar(salvo=false){setResultado(null);setVersao(v=>v+1);setMensagem(salvo===true?"Alteração registrada no ambiente de teste.":"");}
 function paginar(n){setResultado(null);setOffset(n);}
 useEffect(()=>{
  let ativo=true;
  consultarPainelEscopo(cliente,chave,modulo,{limite,offset,...filtros}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
  return()=>{ativo=false;};
 },[cliente,chave,modulo,limite,offset,filtros,versao]);
 if(!resultado)return <p role="status">Carregando dados…</p>;
 if(resultado.erro)return <><p role="alert" className="fleet-error">Consulta indisponível ou acesso não autorizado.</p><button className="fleet-secondary" onClick={()=>recarregar()}>Tentar novamente</button></>;
 const d=resultado.data,agregado=["indicadores","financeiro"].includes(modulo);
 const pag=bloqueado=><PaginacaoEscopo titulo="Registros" offset={offset} limite={limite} quantidade={d.length} bloqueado={bloqueado} mudar={paginar}/>;
 return <><h2>{titulos[modulo]}</h2>{mensagem&&<p role="status">{mensagem}</p>}
 {modulo!=="usuarios"&&<button type="button" className="fleet-secondary" onClick={()=>recarregar()}>Atualizar dados</button>}
 {["eventos","custos","parcelas"].includes(modulo)&&<form className="fleet-filters stock-offset" onSubmit={e=>{e.preventDefault();setResultado(null);setOffset(0);setFiltros({inicio,fim});}}>
  <label>Início<input type="date" value={inicio} onChange={e=>setInicio(e.target.value)}/></label><label>Fim<input type="date" min={inicio||undefined} value={fim} onChange={e=>setFim(e.target.value)}/></label><button className="fleet-action">Filtrar período</button>
 </form>}
 {agregado?<div className="fleet-kpis stock-offset">{Object.entries(d).filter(([k])=>Object.hasOwn(indicadores,k)).map(([k,v])=><div className="fleet-kpi" key={k}><span>{indicadores[k]}</span><strong>{modulo==="financeiro"?moeda(v):v}</strong></div>)}</div>:
 modulo==="usuarios"?<GestaoVinculos cliente={cliente} chave={chave} usuario={usuario} nomeUsuario={nomeUsuario} nomePerfil={nomePerfil} data={d} modoReal atualizar={recarregar} paginacao={pag}/>:
 <><div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{colunas[modulo].map(([c])=><th key={c} scope="col">{c}</th>)}</tr></thead><tbody>{d.map((r,i)=><tr key={r.id??r.uid??r.chave??r.item_id??r.parcela_id??i}>{colunas[modulo].map(([c,k])=><td key={c}>{valor(r,k)}</td>)}</tr>)}</tbody></table></div>{!d.length&&<p className="fleet-muted">Nenhum registro neste escopo.</p>}{pag(false)}</>}
 </>;
}
