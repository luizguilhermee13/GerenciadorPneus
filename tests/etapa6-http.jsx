// Entrada exclusiva do teste de navegador via servidor Vite local.
// Não é referenciada pelo app nem pelo build Vercel.
import {createRoot} from "react-dom/client";
import {ConferenciasEscopo,NotasManuaisEscopo} from "../src/pages/Etapa6/RegistrosManuaisEscopo.jsx";
import CadastrosEscopo from "../src/pages/Etapa6/CadastrosEscopo.jsx";
import AmbienteEscopos from "../src/pages/Etapa6/AmbienteEscopos.jsx";
import OperacoesEscopo from "../src/pages/Etapa6/OperacoesEscopo.jsx";
import PainelEscopo from "../src/pages/Etapa6/PainelEscopo.jsx";
import LogisticaEscopo from "../src/pages/Etapa6/LogisticaEscopo.jsx";
import SucatasEscopo from "../src/pages/Etapa6/SucatasEscopo.jsx";
import CorrecoesEscopo from "../src/pages/Etapa6/CorrecoesEscopo.jsx";
import AjustesEscopo from "../src/pages/Etapa6/AjustesEscopo.jsx";
import EstornosEscopo from "../src/pages/Etapa6/EstornosEscopo.jsx";
import {consultarSucatasEscopo} from "../src/services/sucatasEscopo.js";
import {consultarCorrecoesEscopo} from "../src/services/correcoesEscopo.js";
import {consultarAjustesEscopo,consultarAjustesElegiveisEscopo} from "../src/services/ajustesEscopo.js";
import {consultarEstornosEscopo} from "../src/services/estornosEscopo.js";
import "../src/index.css";
import "../src/App.css";
const params=new URLSearchParams(location.search);
const modulo=params.get("modulo");
const usuario=params.get("usuario");
const chave=JSON.stringify(["027",Number(params.get("garagem"))]);
const cliente={async rpc(nome,args){
  const res=await fetch("/__frota_ci_rpc/"+nome,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(args)});
  const data=await res.json();
  return res.ok?{data,error:null}:{data:null,error:data};
}};
const props={cliente,chave,usuario,modoReal:true,limite:1};
const telas={
  cadastrosPneus:<CadastrosEscopo {...props} tipo="pneus"/>,
  cadastrosCarros:<CadastrosEscopo {...props} tipo="carros"/>,
  conferencias:<ConferenciasEscopo {...props}/>,
  notas:<NotasManuaisEscopo {...props}/>,
  operacoes:<OperacoesEscopo {...props}/>,
  transferencias:<LogisticaEscopo {...props} modulo="transferencias"/>,
  reformadora:<LogisticaEscopo {...props} modulo="reformadora"/>,
  importacoes:<LogisticaEscopo {...props} modulo="importacoes"/>,
  sucatas:<SucatasEscopo {...props} consultar={consultarSucatasEscopo}/>,
  correcoes:<CorrecoesEscopo {...props} consultar={consultarCorrecoesEscopo}/>,
  ajustes:<AjustesEscopo {...props} consultar={consultarAjustesEscopo} consultarElegiveis={consultarAjustesElegiveisEscopo}/>,
  estornos:<EstornosEscopo {...props} consultar={consultarEstornosEscopo} nomeUsuario={id=>id}/>,
};
if(!import.meta.env.DEV||location.hostname!=="127.0.0.1")throw Error("Ensaio exclusivamente local.");
createRoot(document.getElementById("root")).render(<div className="fleet-dashboard fleet-etapa6"><h1>Ensaio HTTP descartável</h1>{modulo==="integrado"?<AmbienteEscopos cliente={cliente} usuario={usuario} limite={1}/>:telas[modulo]??<PainelEscopo {...props} modulo={modulo}/>}</div>);
