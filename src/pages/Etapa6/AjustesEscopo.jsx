import { useEffect,useRef,useState } from "react";
import { solicitarAjusteEscopo,decidirAjusteEscopo } from "../../services/ajustesEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";

const estados={pendente:"Pendente",aprovado:"Aprovado",rejeitado:"Rejeitado"};
function Editor({cliente,chave,editor,fechar,concluir}){
  const [motivo,setMotivo]=useState("");
  const [erro,setErro]=useState("");
  const [enviando,setEnviando]=useState(false);
  const trava=useRef(false);
  const anterior=useRef(null);
  const item=editor.escolha??editor.ajuste;
  async function salvar(e){
    e.preventDefault();
    if(trava.current)return;
    trava.current=true;setEnviando(true);setErro("");
    try{
      if(editor.escolha){
        const campos={...item,motivo:motivo.trim()};
        const assinatura=JSON.stringify(campos);
        const id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
        anterior.current={assinatura,id};
        await solicitarAjusteEscopo(cliente,chave,{...campos,id});
      }else await decidirAjusteEscopo(cliente,chave,{id:item.id,aprovar:editor.aprovar,justificativa:motivo});
      concluir();
    }catch(e){setErro(e.message);}
    finally{trava.current=false;setEnviando(false);}
  }
  return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
    <h2 className="fleet-form-full">{editor.escolha?"Solicitar ajuste":editor.aprovar?"Aprovar ajuste":"Rejeitar ajuste"} · Fogo {item.fogo}</h2>
    <p className="fleet-form-full">{item.origem} → {item.destino}</p>
    {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
    <label className="fleet-form-full">{editor.escolha?"Motivo da solicitação":"Justificativa da decisão"}<input required maxLength={500} disabled={enviando} value={motivo} onChange={e=>setMotivo(e.target.value)}/></label>
    <div className="fleet-form-full stock-actions">
      <button className="fleet-action" disabled={enviando||!motivo.trim()}>{enviando?"Registrando…":"Confirmar"}</button>
      <button type="button" className="fleet-secondary" disabled={enviando} onClick={fechar}>Voltar</button>
    </div>
  </form>;
}
export default function AjustesEscopo({cliente,chave,usuario,consultar,modoReal=false,limite=20,consultarElegiveis}){
  const [resultado,setResultado]=useState(null);
  const [versao,setVersao]=useState(0);
  const [selecao,setSelecao]=useState("");
  const [editor,setEditor]=useState(null);
  const [filtro,setFiltro]=useState("");
  const [mensagem,setMensagem]=useState("");
  const [conferencia,setConferencia]=useState("");
  const [paginas,setPaginas]=useState({offsetAjustes:0,offsetConferencias:0,offsetElegiveis:0});
  function mudarPagina(campo,offset){
    setResultado(null);setEditor(null);setSelecao("");if(campo==="offsetConferencias")setConferencia("");
    setPaginas(p=>({...p,[campo]:offset}));
  }
  function atualizar(salvo=false){
    setPaginas({offsetAjustes:0,offsetConferencias:0,offsetElegiveis:0});setConferencia("");
    setEditor(null);setSelecao("");setResultado(null);
    setMensagem(salvo?(modoReal?"Ação registrada no ambiente de teste.":"Ação registrada na demonstração."):"");setVersao(v=>v+1);
  }
  useEffect(()=>{
    let ativo=true;
    (async()=>{
      const dados=await consultar(cliente,chave,{limite,...paginas});
      if(!modoReal)return dados;
      const elegiveis=conferencia&&dados.perfil==="operador"
        ?await consultarElegiveis(cliente,chave,conferencia,{limite,offset:paginas.offsetElegiveis}):[];
      return {...dados,elegiveis};
    })().then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return ()=>{ativo=false;};
  },[cliente,chave,versao,consultar,limite,paginas,conferencia,consultarElegiveis,modoReal]);
  if(!resultado)return <p role="status">Carregando ajustes…</p>;
  if(resultado.erro)return <><p role="alert" className="fleet-error">Ajustes indisponíveis ou acesso não autorizado.</p><button type="button" className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
  const {perfil,ajustes,conferencias,elegiveis}=resultado.data;
  const escolha=elegiveis.find(p=>JSON.stringify(p)===selecao);
  const filtrados=ajustes.filter(r=>!filtro||r.estado===filtro);
  return <>
    <div className="fleet-toolbar"><div><h2>Ajustes de estoque</h2><p className="fleet-muted">Correção de localização no mesmo escopo, sustentada por conferência física {modoReal?"do ambiente de teste.":"fictícia."}</p></div>
      <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button></div>
    {mensagem&&<p role="status" className="fleet-muted">{mensagem}</p>}
    {modoReal&&<p className="fleet-muted">Indicadores e filtros da página atual, não totais do escopo.</p>}
    <div className="fleet-kpis stock-offset">{Object.entries(estados).map(([k,v])=><div className="fleet-kpi" key={k}><span>{v}</span><strong>{ajustes.filter(r=>r.estado===k).length}</strong></div>)}</div>
    <h2 className="stock-offset">Conferências de referência</h2>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Local","Medida","Sistema original","Físico","Diferença","Saldo atual","Validade"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{conferencias.map(c=><tr key={c.id}><td>{c.localizacao}</td><td>{c.medida}</td><td>{c.sistema}</td><td>{c.fisico}</td><td>{c.fisico-c.sistema}</td><td>{c.saldo_atual}</td><td>{(modoReal?!c.atualizada:c.saldo_atual!==c.sistema)?"Desatualizada":c.fisico===c.sistema?"Sem divergência":"Com divergência"}</td></tr>)}</tbody></table></div>
    {!conferencias.length&&<p className="fleet-muted">Nenhuma conferência neste escopo.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Conferências" offset={paginas.offsetConferencias} limite={limite} quantidade={conferencias.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetConferencias",n)}/>}
    {modoReal&&perfil==="operador"&&<div className="fleet-filters stock-offset"><label>Conferência para ajuste
      <select value={conferencia} disabled={!!editor} onChange={e=>{setConferencia(e.target.value);mudarPagina("offsetElegiveis",0);}}>
        <option value="">Selecione a conferência</option>
        {conferencias.filter(c=>c.atualizada&&c.fisico!==c.sistema).map(c=><option key={c.id} value={c.id}>{c.localizacao} · {c.medida} · {c.id.slice(-8)}</option>)}
      </select></label></div>}
    {perfil==="operador"&&<div className="fleet-filters stock-offset">
      <label>Ajuste elegível<select value={selecao} disabled={!!editor} onChange={e=>setSelecao(e.target.value)}>
        <option value="">Selecione o pneu e destino</option>{elegiveis.map(p=><option key={JSON.stringify(p)} value={JSON.stringify(p)}>Fogo {p.fogo} · {p.origem} → {p.destino}</option>)}
      </select></label><button type="button" className="fleet-action" disabled={!escolha||!!editor} onClick={()=>setEditor({escolha})}>Solicitar ajuste</button>
    </div>}
    {modoReal&&<PaginacaoEscopo titulo="Ajustes elegíveis" offset={paginas.offsetElegiveis} limite={limite} quantidade={elegiveis.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetElegiveis",n)}/>}
    <div className="fleet-filters stock-offset"><label>Estado<select value={filtro} onChange={e=>setFiltro(e.target.value)}><option value="">Todos</option>{Object.entries(estados).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label></div>
    <div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{["Fogo","Origem","Destino","Estado","Motivo","Decisão","Local após ajuste","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{filtrados.map(r=><tr key={r.id}><td>{r.fogo??r.pneu_uid??"—"}</td><td>{r.origem}</td><td>{r.destino}</td><td>{estados[r.estado]}</td><td>{r.motivo}</td><td>{r.justificativa_decisao??"—"}</td><td>{r.depois?.localizacao??r.depois?.posicao??"—"}</td>
      <td>{perfil==="supervisor"&&r.estado==="pendente"&&r.solicitante!==usuario&&<div className="stock-actions">
        <button type="button" className="fleet-action" disabled={!!editor} onClick={()=>setEditor({ajuste:r,aprovar:true})}>Aprovar</button>
        <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({ajuste:r,aprovar:false})}>Rejeitar</button>
      </div>}</td></tr>)}</tbody></table></div>
    {!filtrados.length&&<p className="fleet-muted">Nenhum ajuste neste filtro.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Ajustes" offset={paginas.offsetAjustes} limite={limite} quantidade={ajustes.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetAjustes",n)}/>}
    {editor&&<Editor cliente={cliente} chave={chave} editor={editor} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
  </>;
}
