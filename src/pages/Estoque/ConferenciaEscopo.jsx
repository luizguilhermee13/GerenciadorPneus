import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { montarConferencia, salvarConferencia } from "../../services/conferenciaEscopo.js";

const chave=e=>JSON.stringify([e.empresa,e.garagem,e.medida]);
const rotulo=e=>e.empresa+" · "+(e.garagem??"Sem garagem informada")+" · "+e.medida;
export default function ConferenciaEscopo({operador}) {
  const [escopos,setEscopos]=useState([]);
  const [selecionado,setSelecionado]=useState("");
  const [fisico,setFisico]=useState("");
  const [nota,setNota]=useState("");
  const [historico,setHistorico]=useState([]);
  const [total,setTotal]=useState(0);
  const [pagina,setPagina]=useState(0);
  const [versao,setVersao]=useState(0);
  const [carregando,setCarregando]=useState(true);
  const [salvando,setSalvando]=useState(false);
  const [erro,setErro]=useState("");
  const [mensagem,setMensagem]=useState("");
  const [erroConsulta,setErroConsulta]=useState("");
  const pedido=useRef(null);
  const bloqueio=useRef(false);
  const escopo=escopos.find(e=>chave(e)===selecionado);
  useEffect(()=>{
    let ativo=true;
    async function consultar(){
      try{
        const [s,h]=await Promise.all([
          supabase.rpc("listar_escopos_estoque"),
          supabase.from("estoque_conferencias_escopo").select("*",{count:"exact"}).order("criado_em",{ascending:false}).order("id").range(pagina*20,pagina*20+19),
        ]);
        if(s.error||h.error)throw s.error||h.error;
        if(ativo){setEscopos(s.data??[]);setHistorico(h.data??[]);setTotal(h.count??0);setErroConsulta("");}
      }catch(e){if(ativo){setErroConsulta(e.message||"Falha ao consultar estoque.");setEscopos([]);setHistorico([]);setTotal(0);}}
      finally{if(ativo)setCarregando(false);}
    }
    consultar();return()=>{ativo=false;};
  },[pagina,versao]);
  function atualizar(){setCarregando(true);setVersao(v=>v+1);}
  async function salvar(e){
    e.preventDefault();
    if(bloqueio.current)return;
    bloqueio.current=true;setSalvando(true);setErro("");setMensagem("");
    try{
      const registro=montarConferencia(escopo,fisico,nota);
      const assinatura=JSON.stringify(registro);
      if(pedido.current&&pedido.current.assinatura!==assinatura)throw new Error("Confira o histórico do envio anterior antes de alterar a contagem.");
      if(!pedido.current)pedido.current={id:crypto.randomUUID(),assinatura};
      await salvarConferencia(supabase,pedido.current.id,registro);
      pedido.current=null;setFisico("");setNota("");setMensagem("Conferência registrada. Nenhum pneu foi movimentado.");setPagina(0);atualizar();
    }catch(e){setErro(e.message||"Não foi possível salvar.");}
    finally{bloqueio.current=false;setSalvando(false);}
  }
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar"><div><h1>Conferência de estoque</h1><p>Saldo digital e contagem física por empresa, garagem e medida.</p></div><Link className="fleet-secondary" to="/estoque">Voltar ao estoque</Link></div>
    <p className="fleet-warning">Somente pneus com posição ESTOQUE entram na conferência. Sem garagem informada é um grupo cadastral, não uma localização física confirmada. Confira o grupo correto antes de registrar. A conferência não ajusta nem movimenta pneus.</p>
    {erroConsulta&&<p role="alert" className="fleet-error">{erroConsulta}</p>}
    {mensagem&&<p role="status" className="fleet-panel">{mensagem}</p>}
    <section className="fleet-panel"><div className="fleet-toolbar"><h2>Saldo para conferência</h2><button className="fleet-secondary" disabled={carregando||salvando} onClick={atualizar}>Atualizar saldo</button></div>
      {carregando?<p role="status">Consultando estoque…</p>:!escopos.length?<p>Nenhum escopo disponível.</p>:<form className="fleet-form" onSubmit={salvar}>
        <label className="fleet-form-full">Empresa · garagem · medida<select required value={selecionado} disabled={salvando} onChange={e=>{setSelecionado(e.target.value);setFisico("");setNota("");}}><option value="">Selecione</option>{escopos.map(e=><option key={chave(e)} value={chave(e)}>{rotulo(e)}</option>)}</select></label>
        {escopo&&<p className="fleet-form-full">Saldo do sistema: <strong>{escopo.sistema}</strong> pneus</p>}
        {operador&&escopo&&<>
          <label>Quantidade física<input type="number" min="0" max="2147483647" step="1" required value={fisico} disabled={salvando} onChange={e=>setFisico(e.target.value)}/></label>
          <p>Diferença: {fisico===""?"—":Number(fisico)-Number(escopo.sistema)}</p>
          <label className="fleet-form-full">Observação / justificativa<textarea value={nota} maxLength={1000} required={fisico!==""&&Number(fisico)!==Number(escopo.sistema)} disabled={salvando} onChange={e=>setNota(e.target.value)}/></label>
          <button className="fleet-action" disabled={salvando||carregando}>{salvando?"Salvando…":"Registrar conferência"}</button>
        </>}
        {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
      </form>}
    </section>
    <section className="fleet-panel"><h2>Histórico de conferências</h2>
      {carregando?<p>Carregando…</p>:<div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Data","Escopo","Sistema","Físico","Diferença","Observação"].map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{historico.map(e=><tr key={e.id}><td>{new Date(e.criado_em).toLocaleString("pt-BR")}</td><td>{rotulo(e)}</td><td>{e.sistema}</td><td>{e.fisico}</td><td>{e.fisico-e.sistema}</td><td>{e.observacao||"—"}</td></tr>)}{!historico.length&&<tr><td colSpan={6}>Nenhuma conferência registrada.</td></tr>}</tbody></table></div>}
      <div className="fleet-toolbar"><button className="fleet-secondary" disabled={carregando||salvando||!pagina} onClick={()=>{setCarregando(true);setPagina(p=>p-1);}}>Anterior</button><span>{total} registros</span><button className="fleet-secondary" disabled={carregando||salvando||(pagina+1)*20>=total} onClick={()=>{setCarregando(true);setPagina(p=>p+1);}}>Próxima</button></div>
    </section>
  </div>;
}
