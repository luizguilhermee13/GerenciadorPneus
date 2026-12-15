import { useEffect,useState } from "react";
import { Link, useLocation } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
const configs={
 movimentacoes:{titulo:"Histórico de movimentações",tabela:"movimentacoes",ordem:"data_movimento",campos:[["numero_fogo","Nº fogo"],["data_movimento","Data"],["id_carro_origem","Veículo origem (ID)"],["posicao_origem","Posição origem"],["id_carro_destino","Veículo destino (ID)"],["posicao_destino","Posição destino"],["sulco_na_saida","Sulco"],["motivo_saida","Motivo"],["destino_pneu_velho","Destino"],["km_no_momento","KM"]]},
 calibragem:{titulo:"Histórico de calibragens",tabela:"calibragem",ordem:"data_calibragem",campos:[["data_calibragem","Data"],["id_carro","Veículo (ID)"],["responsavel","Responsável"]]},
 equipamentos:{titulo:"Equipamentos",tabela:"equipamentos",ordem:"nome",campos:[["nome","Equipamento"],["valor","Valor"],["fornecedor","Fornecedor"]]},
 calibragemRegistros:{titulo:"Registros de pressão por pneu",tabela:"frota_registros",ordem:"criado_em",tipo:"calibragem",campos:[["criado_em","Data"],["empresa","Empresa"],["numero_fogo","Nº fogo"],["pressao","Pressão registrada"],["origem","Posição registrada"],["observacao","Observação"]]},
 km:{titulo:"Controle de KM — registros de frota",tabela:"frota_registros",ordem:"criado_em",tipo:"controle-km",campos:[["criado_em","Data"],["carro","Carro"],["odometro","Odômetro"],["tipo","Tipo de registro"],["observacao","Observação"]]},
};
export default function HistoricoOperacional({ modulo, operador }){
 const config=configs[modulo];
 const {state}=useLocation();
 const [pagina,setPagina]=useState(0);
 const [versao,setVersao]=useState(0);
 const [dados,setDados]=useState([]);
 const [total,setTotal]=useState(0);
 const [erro,setErro]=useState("");
 const [loading,setLoading]=useState(true);
 useEffect(()=>{
  let ativo=true;setLoading(true);setErro("");
  async function carregar(){
   try{
    let q=supabase.from(config.tabela).select("id,"+config.campos.map(([k])=>k).join(","),{count:"exact"}).order(config.ordem,{ascending:false}).order("id");
    if(config.tipo)q=q.eq("tipo",config.tipo);
    const {data,count,error}=await q.range(pagina*50,pagina*50+49);
    if(error)throw error;
    if(ativo){setDados(data||[]);setTotal(count??0);}
   }catch(e){if(ativo){setErro(e.message);setDados([]);setTotal(0);}}
   finally{if(ativo)setLoading(false);}
  }
  carregar();return()=>{ativo=false;};
 },[config,pagina,versao]);
 return <div className="fleet-dashboard"><div className="fleet-toolbar"><div><h1>{config.titulo}</h1><p>Consulta de registros existentes no Supabase — somente leitura</p></div><button className="fleet-action" disabled={loading} onClick={()=>setVersao(v=>v+1)}>Atualizar</button></div>
 {state?.mensagem && <p role="status" className="fleet-panel">{state.mensagem}</p>}
 {operador && <div className="fleet-toolbar">
 {(modulo==="calibragem"||modulo==="calibragemRegistros") && <><Link className="fleet-action" to="/calibragem/atualizar">Registrar calibragem</Link><Link className="fleet-secondary" to={modulo==="calibragem"?"/calibragem/registros":"/calibragem"}>{modulo==="calibragem"?"Registros de pressão":"Histórico legado"}</Link></>}
 {modulo==="km" && <Link className="fleet-action" to="/controle-km/registrar">Registrar quilometragem</Link>}
 </div>}
 {erro?<p className="fleet-error" role="alert">{erro}</p>:loading?<p>Carregando...</p>:<section className="fleet-panel"><div className="fleet-scroll"><table className="fleet-table"><thead><tr>{config.campos.map(([k,l])=><th key={k}>{l}</th>)}</tr></thead><tbody>{dados.map(r=><tr key={r.id}>{config.campos.map(([k])=><td key={k}>{r[k]??"—"}</td>)}</tr>)}{!dados.length&&<tr><td colSpan={config.campos.length}>Nenhum registro cadastrado.</td></tr>}</tbody></table></div></section>}
 <div className="fleet-toolbar"><button className="fleet-secondary" disabled={loading||!pagina} onClick={()=>setPagina(p=>p-1)}>Anterior</button><span>{total} registros • Página {pagina+1} de {Math.max(1,Math.ceil(total/50))}</span><button className="fleet-secondary" disabled={loading||(pagina+1)*50>=total} onClick={()=>setPagina(p=>p+1)}>Próxima</button></div>
 <Link className="fleet-text-link" to="/">Voltar ao dashboard</Link></div>;
}
