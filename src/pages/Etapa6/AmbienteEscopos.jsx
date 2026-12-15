import {useEffect,useState} from "react";
import {chaveEscopo,escopoSelecionado,obterVinculos} from "../../services/escopos.js";
import {modulosAutorizados,moduloAutorizado} from "../../services/modulosEscopo.js";
import {ConferenciasEscopo,NotasManuaisEscopo} from "./RegistrosManuaisEscopo.jsx";
import CadastrosEscopo from "./CadastrosEscopo.jsx";
import OperacoesEscopo from "./OperacoesEscopo.jsx";
import PainelEscopo from "./PainelEscopo.jsx";
import LogisticaEscopo from "./LogisticaEscopo.jsx";
import SucatasEscopo from "./SucatasEscopo.jsx";
import CorrecoesEscopo from "./CorrecoesEscopo.jsx";
import AjustesEscopo from "./AjustesEscopo.jsx";
import EstornosEscopo from "./EstornosEscopo.jsx";
import {consultarSucatasEscopo} from "../../services/sucatasEscopo.js";
import {consultarCorrecoesEscopo} from "../../services/correcoesEscopo.js";
import {consultarAjustesEscopo,consultarAjustesElegiveisEscopo} from "../../services/ajustesEscopo.js";
import {consultarEstornosEscopo} from "../../services/estornosEscopo.js";

const nomes={administrador:"Administrador",supervisor:"Supervisor",operador:"Operador",financeiro:"Financeiro",consulta:"Consulta"};
const nomeUsuario=id=>id;
function Conteudo({modulo,...props}){
 switch(modulo){
  case "conferencias":return <ConferenciasEscopo {...props}/>;
  case "notas":return <NotasManuaisEscopo {...props}/>;
  case "pneus":return <CadastrosEscopo {...props} tipo="pneus"/>;
  case "veiculos":return <CadastrosEscopo {...props} tipo="carros"/>;
  case "operacoes":return <OperacoesEscopo {...props}/>;
  case "transferencias":case "reformadora":case "importacoes":return <LogisticaEscopo {...props} modulo={modulo}/>;
  case "sucatas":return <SucatasEscopo {...props} consultar={consultarSucatasEscopo}/>;
  case "correcoes":return <CorrecoesEscopo {...props} consultar={consultarCorrecoesEscopo}/>;
  case "ajustes":return <AjustesEscopo {...props} consultar={consultarAjustesEscopo} consultarElegiveis={consultarAjustesElegiveisEscopo}/>;
  case "estornos":return <EstornosEscopo {...props} consultar={consultarEstornosEscopo} nomeUsuario={nomeUsuario}/>;
  default:return <PainelEscopo {...props} modulo={modulo}/>;
 }
}
// Identidade deve vir do adaptador autenticado. O ensaio injeta a identidade
// sintética, mas o servidor continua responsável por toda autorização.
export default function AmbienteEscopos({cliente,usuario,limite=20}){
 return <SessaoEscopos key={usuario} cliente={cliente} usuario={usuario} limite={limite}/>;
}
function SessaoEscopos({cliente,usuario,limite}){
 const [estado,setEstado]=useState(null),[versao,setVersao]=useState(0),[chave,setChave]=useState(""),[preferido,setPreferido]=useState("");
 function atualizar(){setEstado(null);setVersao(v=>v+1);}
 function selecionarEscopo(n){setChave(n);setPreferido("");atualizar();}
 function selecionarModulo(n){setPreferido(n);atualizar();}
 useEffect(()=>{
  let ativo=true;
  obterVinculos(cliente).then(vinculos=>{if(ativo)setEstado({vinculos,cliente});},()=>{if(ativo)setEstado({erro:true,cliente});});
  return()=>{ativo=false;};
 },[cliente,versao]);
 // Evita exibir resultado do cliente anterior se a sessão for substituída.
 const atual=estado?.cliente===cliente?estado:null;
 const vinculos=atual?.vinculos??[];
 const vinculo=escopoSelecionado(vinculos,chave);
 const grupos=modulosAutorizados(vinculo),modulo=moduloAutorizado(grupos,preferido);
 return <div className="fleet-dashboard fleet-etapa6">
  <h1>Ambiente integrado de homologação</h1>
  <p className="fleet-warning">Ensaio isolado. Os módulos consultam a API autorizada. Ao trocar de escopo ou módulo, formulários não enviados são descartados; uma gravação já enviada pode concluir no escopo original.</p>
  <section className="fleet-panel fleet-filters">
   <label>Empresa e garagem<select aria-label="Empresa e garagem" disabled={!atual||!!atual.erro} value={vinculo?chave:""} onChange={e=>selecionarEscopo(e.target.value)}>
    <option value="">Selecione o escopo</option>
    {vinculos.map(v=><option key={chaveEscopo(v)} value={chaveEscopo(v)}>Empresa {v.empresa} · Garagem {v.garagem_id}</option>)}
   </select></label>
   <p>Perfil no escopo: <strong>{nomes[vinculo?.perfil]??"Nenhum"}</strong></p>
   <button type="button" className="fleet-secondary" disabled={!atual} onClick={atualizar}>Atualizar permissões</button>
  </section>
  {!atual?<p role="status">Consultando vínculos…</p>:atual.erro?<p role="alert" className="fleet-error">Não foi possível consultar os vínculos. Nenhum módulo disponível.</p>:
   !vinculos.length?<p role="alert">Nenhum vínculo autorizado.</p>:!vinculo?<p role="status">{chave?"Escopo não autorizado. Selecione outro vínculo.":"Selecione uma empresa e garagem."}</p>:
   <section className="fleet-panel"><nav aria-label="Módulos autorizados">{grupos.map(g=><div key={g.titulo} className="stock-offset"><h2>{g.titulo}</h2><div className="stock-actions">{g.modulos.map(m=><button type="button" key={m.id} aria-pressed={modulo===m.id} className={modulo===m.id?"fleet-action":"fleet-secondary"} onClick={()=>selecionarModulo(m.id)}>{m.rotulo}</button>)}</div></div>)}</nav>
   <div className="stock-offset">{modulo&&<Conteudo key={JSON.stringify([usuario,chave,vinculo.perfil,vinculo.revisao,modulo,versao])} cliente={cliente} usuario={usuario} chave={chave} modulo={modulo} modoReal limite={limite}/>}</div></section>}
 </div>;
}
