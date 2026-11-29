import { useEffect, useState } from "react";
import { Link, useLocation } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
const campos = [["Emp","Empresa"],["Nr Pneu","Nº fogo"],["dot","DOT"],["marca","Marca"],["medida","Medida"],["vida","Vida"],["sulco_atual","Sulco (mm)"],["km_rodada","KM"],["posicao","Posição"],["localizacao","Localização"],["garagem","Garagem"]];
const filtros = [["Emp","Empresa"],["Nr Pneu","Nº fogo"],["marca","Marca"],["medida","Medida"],["posicao","Posição"],["localizacao","Localização"],["garagem","Garagem"]];
const vazio = Object.fromEntries(filtros.map(([k])=>[k,""]));
const tamanho = 50;
export default function PesquisaPneus({ modo="todos", operador }) {
  const { state } = useLocation();
  const [rascunho,setRascunho]=useState(vazio);
  const [consulta,setConsulta]=useState({ filtros:vazio,pagina:0,versao:0 });
  const [resultado,setResultado]=useState({dados:[],total:0});
  const [carregando,setCarregando]=useState(true);
  const [erro,setErro]=useState("");
  useEffect(()=>{
    let ativo=true;
    async function carregar(){
      setCarregando(true);setErro("");
      try {
        let q=supabase.from("pneus").select(["uid", ...campos.map(([campo]) => '"'+campo+'"')].join(","),{count:"exact"}).order("uid");
        if(modo==="estoque") q=q.ilike("posicao","ESTOQUE");
        for(const [campo,valor] of Object.entries(consulta.filtros)){
          if(valor.trim()) q=q.ilike(campo,"%"+valor.trim().replace(/[%_]/g,"")+"%");
        }
        const {data,count,error}=await q.range(consulta.pagina*tamanho,(consulta.pagina+1)*tamanho-1);
        if(error) throw error;
        if(ativo) setResultado({dados:data||[],total:count??0});
      } catch(e){if(ativo) {setErro(e.message);setResultado({dados:[],total:0});}}
      finally{if(ativo)setCarregando(false);}
    }
    carregar();return()=>{ativo=false;};
  },[consulta,modo]);
  const paginas=Math.max(1,Math.ceil(resultado.total/tamanho));
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar"><div><h1>{modo==="estoque"?"Estoque digital — registros":modo==="localizacao"?"Localização dos pneus":"Pesquisa de pneus"}</h1><p>{resultado.total.toLocaleString("pt-BR")} registros encontrados</p></div>{operador && <Link className="fleet-action" to="/pneus/cadastro">Cadastrar pneu</Link>}</div>
    {state?.mensagem && <p role="status" className="fleet-panel">{state.mensagem}</p>}
    <form className="fleet-panel fleet-filters" onSubmit={e=>{e.preventDefault();setConsulta({filtros:{...rascunho},pagina:0,versao:consulta.versao+1});}}>
      {filtros.map(([k,label])=><label key={k}>{label}<input value={rascunho[k]} onChange={e=>setRascunho(v=>({...v,[k]:e.target.value}))}/></label>)}
      <button className="fleet-action" disabled={carregando}>Pesquisar</button><button type="button" className="fleet-secondary" onClick={()=>{setRascunho(vazio);setConsulta({filtros:vazio,pagina:0,versao:consulta.versao+1});}}>Limpar</button>
    </form>
    {erro?<p role="alert" className="fleet-error">{erro}</p>:carregando?<p role="status">Carregando...</p>:<section className="fleet-panel"><div className="fleet-scroll"><table className="fleet-table"><thead><tr>{campos.map(([k,l])=><th key={k}>{l}</th>)}<th>Ações</th></tr></thead><tbody>{resultado.dados.map(p=><tr key={p.uid}>{campos.map(([k])=><td key={k}>{p[k]??"—"}</td>)}<td><Link className="fleet-text-link" to={"/pneus/rastreio/"+encodeURIComponent(p.uid)}>Rastreio</Link>{operador && <>{" · "}<Link className="fleet-text-link" to={"/pneus/editar/"+encodeURIComponent(p["Emp"])+"/"+encodeURIComponent(p["Nr Pneu"])}>Editar</Link></>}</td></tr>)}{!resultado.dados.length&&<tr><td colSpan={campos.length+1}>Nenhum registro encontrado.</td></tr>}</tbody></table></div></section>}
    <div className="fleet-toolbar"><button className="fleet-secondary" disabled={carregando||consulta.pagina===0} onClick={()=>setConsulta(v=>({...v,pagina:v.pagina-1}))}>Anterior</button><span>Página {consulta.pagina+1} de {paginas}</span><button className="fleet-secondary" disabled={carregando||consulta.pagina+1>=paginas} onClick={()=>setConsulta(v=>({...v,pagina:v.pagina+1}))}>Próxima</button></div>
  </div>;
}
