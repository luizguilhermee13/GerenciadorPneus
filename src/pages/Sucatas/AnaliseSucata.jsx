import { useEffect,useRef,useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { identidadePneu,textoAnalise,motivoBloqueio } from "../../services/analiseSucata.js";

const estados={analise:"Em análise",favoravel:"Parecer favorável — sem baixa",rejeitada:"Rejeitada"};
const data=valor=>valor?new Date(valor).toLocaleString("pt-BR"):"—";
const erroTexto=e=>e?.code==="23505"?"Já existe uma análise ativa para o pneu. Confira a fila.":e?.message||"Não foi possível concluir.";
function HistoricoColetas({titulo,resultado}){
  return <section className="fleet-panel"><h2>{titulo}</h2><p>{resultado.count??0} registros; até 50 exibidos.</p>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr><th>Nº fogo</th><th>Situação</th><th>Serviço</th><th>Entrega</th></tr></thead><tbody>
      {(resultado.data??[]).map(i=><tr key={i.id}><td>{i.numero_fogo}</td><td>{i.status_item??"—"}</td><td>{i.motivo_saida??"—"}</td><td>{i.data_entrega??"—"}</td></tr>)}
      {!resultado.data?.length&&<tr><td colSpan={4}>Nenhum registro.</td></tr>}
    </tbody></table></div></section>;
}
export default function AnaliseSucata({operador}){
  const [empresa,setEmpresa]=useState("");
  const [fogo,setFogo]=useState("");
  const [resultado,setResultado]=useState(null);
  const [motivo,setMotivo]=useState("");
  const [estado,setEstado]=useState("analise");
  const [pagina,setPagina]=useState(0);
  const [versao,setVersao]=useState(0);
  const [fila,setFila]=useState(null);
  const [selecionado,setSelecionado]=useState(null);
  const [decisao,setDecisao]=useState("rejeitada");
  const [justificativa,setJustificativa]=useState("");
  const [ocupado,setOcupado]=useState(false);
  const [erro,setErro]=useState("");
  const [mensagem,setMensagem]=useState("");
  const trava=useRef(false);
  const chave=[estado,pagina,versao].join(":");
  useEffect(()=>{
    let ativo=true;
    async function carregar(){
      try{
        const {data,error,count}=await supabase.from("pneu_analises_sucata").select("*",{count:"exact"}).eq("estado",estado).order("criado_em",{ascending:false}).order("id").range(pagina*20,pagina*20+19);
        if(error)throw error;
        if(ativo)setFila({chave,dados:data??[],total:count??0});
      }catch(e){if(ativo)setFila({chave,erro:erroTexto(e)});}
    }
    carregar();return()=>{ativo=false;};
  },[estado,pagina,versao,chave]);
  async function executar(acao){
    if(trava.current)return;
    trava.current=true;setOcupado(true);setErro("");setMensagem("");
    try{await acao();}catch(e){setErro(erroTexto(e));}finally{trava.current=false;setOcupado(false);}
  }
  async function buscar(e){
    e.preventDefault();
    await executar(async()=>{
      setResultado(null);setMotivo("");
      const identidade=identidadePneu(empresa,fogo);
      const p=await supabase.from("pneus").select('uid,"Emp","Nr Pneu",marca,medida,vida,dot,posicao,garagem,status_pneu,sulco_atual,km_rodada').eq("Emp",identidade.empresa).eq("Nr Pneu",identidade.fogo).maybeSingle();
      if(p.error)throw p.error;
      if(!p.data)throw new Error("Pneu não encontrado.");
      const campos="id,numero_fogo,status_item,motivo_saida,data_entrega";
      const [vinculos,legado,abertas,ambiguas]=await Promise.all([
        supabase.from("itens_coleta").select(campos,{count:"exact"}).eq("pneu_uid",p.data.uid).order("id").limit(50),
        supabase.from("itens_coleta").select(campos,{count:"exact"}).is("pneu_uid",null).eq("numero_fogo",p.data["Nr Pneu"]).order("id").limit(50),
        supabase.from("itens_coleta").select("id",{count:"exact",head:true}).eq("pneu_uid",p.data.uid).eq("status_item","NA REFORMADORA"),
        supabase.from("itens_coleta").select("id",{count:"exact",head:true}).is("pneu_uid",null).eq("numero_fogo",p.data["Nr Pneu"]).eq("status_item","NA REFORMADORA"),
      ]);
      for(const r of [vinculos,legado,abertas,ambiguas])if(r.error)throw r.error;
      setResultado({pneu:p.data,vinculos,legado,bloqueio:motivoBloqueio(p.data,abertas.count,ambiguas.count)});
    });
  }
  function atualizar(destino){setSelecionado(null);setEstado(destino);setPagina(0);setVersao(v=>v+1);}
  async function abrir(e){
    e.preventDefault();
    await executar(async()=>{
      if(!operador)throw new Error("Acesso de operador necessário.");
      if(!resultado)throw new Error("Consulte um pneu primeiro.");
      const {data,error}=await supabase.from("pneu_analises_sucata").insert({id:crypto.randomUUID(),pneu_uid:resultado.pneu.uid,motivo:textoAnalise(motivo)}).select("id").single();
      if(error||!data)throw error||new Error("Análise não confirmada.");
      setMotivo("");setMensagem("Pneu encaminhado para análise, sem baixa física.");atualizar("analise");
    });
  }
  async function decidir(e){
    e.preventDefault();
    await executar(async()=>{
      if(!operador)throw new Error("Acesso de operador necessário.");
      if(!selecionado||selecionado.estado!=="analise")throw new Error("Selecione uma análise pendente.");
      const {data,error}=await supabase.from("pneu_analises_sucata").update({estado:decisao,justificativa:textoAnalise(justificativa)}).eq("id",selecionado.id).eq("estado","analise").select("id").single();
      if(error||!data)throw error||new Error("Decisão não confirmada.");
      setMensagem("Parecer registrado. Nenhuma baixa física foi executada.");setJustificativa("");atualizar(decisao);
    });
  }
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar"><div><h1>Rastreabilidade e análise de sucata</h1><p>Identidade por empresa e número de fogo.</p></div><Link className="fleet-secondary" to="/pneus/busca">Consultar pneus</Link></div>
    <p className="fleet-warning">Parecer favorável não é autorização de baixa física. A associação a veículo e garagem ainda precisa ser confirmada. Coletas antigas sem vínculo individual são apenas possíveis correspondências.</p>
    {erro&&<p role="alert" className="fleet-error">{erro}</p>}{mensagem&&<p role="status" className="fleet-panel">{mensagem}</p>}
    <section className="fleet-panel"><h2>Consultar identidade do pneu</h2><form className="fleet-form" onSubmit={buscar}>
      <label>Empresa<input required value={empresa} disabled={ocupado} onChange={e=>{setEmpresa(e.target.value);setResultado(null);setMotivo("");}}/></label>
      <label>Nº fogo<input required value={fogo} disabled={ocupado} onChange={e=>{setFogo(e.target.value);setResultado(null);setMotivo("");}}/></label>
      <button className="fleet-action" disabled={ocupado}>Consultar histórico</button>
    </form></section>
    {resultado&&<>
      <section className="fleet-panel"><h2>{resultado.pneu["Emp"]} / {resultado.pneu["Nr Pneu"]}</h2>
        <p>Marca: {resultado.pneu.marca??"—"} · Medida: {resultado.pneu.medida??"—"} · Vida: {resultado.pneu.vida??"—"} · DOT: {resultado.pneu.dot??"—"}</p>
        <p>Posição: {resultado.pneu.posicao??"Não informada"} · Garagem: {resultado.pneu.garagem??"Não informada"} · Situação: {resultado.pneu.status_pneu??"—"}</p>
        {resultado.bloqueio&&<p className="fleet-warning">{resultado.bloqueio}</p>}
        {operador&&<form className="fleet-form" onSubmit={abrir}><label className="fleet-form-full">Motivo da análise<textarea required maxLength={500} value={motivo} disabled={ocupado} onChange={e=>setMotivo(e.target.value)}/></label><button className="fleet-action" disabled={ocupado}>Enviar para análise</button></form>}
      </section>
      <HistoricoColetas titulo="Coletas com vínculo confirmado" resultado={resultado.vinculos}/>
      <HistoricoColetas titulo="Possíveis correspondências antigas — sem confirmação" resultado={resultado.legado}/>
    </>}
    <section className="fleet-panel"><h2>Fila de análises</h2>
      <div className="fleet-toolbar"><label>Situação<select value={estado} disabled={ocupado} onChange={e=>atualizar(e.target.value)}>{Object.entries(estados).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label><button className="fleet-secondary" disabled={ocupado} onClick={()=>{setSelecionado(null);setJustificativa("");setVersao(v=>v+1);}}>Atualizar</button></div>
      {fila?.chave!==chave?<p role="status">Carregando…</p>:fila.erro?<p role="alert" className="fleet-error">{fila.erro}</p>:<div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Pneu","Data","Motivo","Situação","Decisão","Detalhe"].map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{fila.dados.map(a=><tr key={a.id}><td>{a.empresa} / {a.fogo}</td><td>{data(a.criado_em)}</td><td>{a.motivo}</td><td>{estados[a.estado]}</td><td>{a.justificativa??"—"}</td><td><button className="fleet-text-link" disabled={ocupado} onClick={()=>{setSelecionado(a);setDecisao("rejeitada");setJustificativa("");}}>Ver</button></td></tr>)}{!fila.dados.length&&<tr><td colSpan={6}>Nenhuma análise nesta fila.</td></tr>}</tbody></table></div>}
      <div className="fleet-toolbar"><button className="fleet-secondary" disabled={ocupado||!pagina} onClick={()=>{setPagina(v=>v-1);setSelecionado(null);}}>Anterior</button><span>{fila?.chave===chave?fila.total??0:0} registros</span><button className="fleet-secondary" disabled={ocupado||fila?.chave!==chave||(pagina+1)*20>=(fila.total??0)} onClick={()=>{setPagina(v=>v+1);setSelecionado(null);}}>Próxima</button></div>
    </section>
    {selecionado&&<section className="fleet-panel"><h2>Ficha {selecionado.empresa} / {selecionado.fogo}</h2><p>{selecionado.motivo} · {estados[selecionado.estado]}</p><p>Posição na abertura: {selecionado.dados?.posicao??"Não informada"} · Garagem: {selecionado.dados?.garagem??"Não informada"}</p><p>Decisão: {data(selecionado.decidido_em)} · {selecionado.justificativa??"—"}</p>
      {operador&&selecionado.estado==="analise"&&<form className="fleet-form" onSubmit={decidir}><label>Parecer<select disabled={ocupado} value={decisao} onChange={e=>setDecisao(e.target.value)}><option value="rejeitada">Rejeitar análise</option><option value="favoravel">Favorável à verificação física</option></select></label><label className="fleet-form-full">Justificativa<textarea required maxLength={500} disabled={ocupado} value={justificativa} onChange={e=>setJustificativa(e.target.value)}/></label><button className="fleet-action" disabled={ocupado}>Registrar parecer</button></form>}
    </section>}
  </div>;
}
