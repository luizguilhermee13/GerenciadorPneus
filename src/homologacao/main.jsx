import {StrictMode} from "react";
import {createRoot} from "react-dom/client";
import {createClient} from "@supabase/supabase-js";
import {validarConfigHomologacao} from "../services/configHomologacao.js";
import HomologacaoApp from "./HomologacaoApp.jsx";
import "../index.css";
import "../App.css";

const root=createRoot(document.getElementById("root"));
let config=null;
try{config=validarConfigHomologacao({...import.meta.env.VITE_FROTA_CONFIG_HOMOLOGACAO,autorizada:"sim"});}catch{/* Falha fechada fora do build dedicado. */}
if(!config)root.render(<main className="fleet-signin"><p role="alert">Homologação não configurada.</p></main>);
else{
 const cliente=createClient(config.url,config.chave,{auth:{persistSession:false,autoRefreshToken:true,detectSessionInUrl:false}});
 root.render(<StrictMode><HomologacaoApp cliente={cliente} referencia={config.ref}/></StrictMode>);
}
