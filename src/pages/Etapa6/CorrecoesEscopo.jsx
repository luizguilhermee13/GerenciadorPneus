import { useEffect,useRef,useState } from "react";
import { solicitarCorrecaoEscopo,decidirCorrecaoEscopo,estadosCorrecao } from "../../services/correcoesEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";

const tipoNome=t=>t==="sulco"?"Sulco":"Calibragem";
const valor=(t,d)=>t==="sulco"?d.mm+" mm":d.antes+" → "+d.depois+" PSI";
function Editor({cliente,chave,editor,fechar,concluir}){
  const m=editor.medicao;
  const [mm,setMm]=useState(String(m?.dados_originais.mm??""));
  const [antes,setAntes]=useState(String(m?.dados_originais.antes??""));
  const [depois,setDepois]=useState(String(m?.dados_originais.depois??""));
  const [texto,setTexto]=useState("");
  const [erro,setErro]=useState("");
  const [enviando,setEnviando]=useState(false);
  const trava=useRef(false);
  const anterior=useRef(null);
  async function salvar(e){
    e.preventDefault();
    if(trava.current)return;
    trava.current=true;
    setEnviando(true);
    setErro("");
    try{
      if(m){
        const dados=m.tipo==="sulco"?{mm:Number(mm)}:{antes:Number(antes),depois:Number(depois)};
        const campos={evento:m.evento_id,tipo:m.tipo,dados,motivo:texto.trim()};
        const assinatura=JSON.stringify(campos);
        const id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
        anterior.current={assinatura,id};
        await solicitarCorrecaoEscopo(cliente,chave,{...campos,id});
      }else await decidirCorrecaoEscopo(cliente,chave,{id:editor.correcao.id,aprovar:editor.aprovar,justificativa:texto});
      concluir();
    }catch(e){setErro(e.message);}
    finally{trava.current=false;setEnviando(false);}
  }
  return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
    <h2 className="fleet-form-full">{m?"Solicitar correção":editor.aprovar?"Aprovar correção":"Rejeitar correção"} · {tipoNome(m?.tipo??editor.correcao.tipo)}</h2>
    <p className="fleet-muted fleet-form-full">Original: {valor(m?.tipo??editor.correcao.tipo,m?.dados_originais??editor.correcao.original)}</p>
    {!m&&<p className="fleet-form-full">Proposto: {valor(editor.correcao.tipo,editor.correcao.proposto)}</p>}
    {erro&&<p className="fleet-error fleet-form-full" role="alert">{erro}</p>}
    {m?.tipo==="sulco"&&<label>Sulco corrigido (mm)<input type="number" min="0" max="999.999" step="0.001" required disabled={enviando} value={mm} onChange={e=>setMm(e.target.value)}/></label>}
    {m?.tipo==="calibragem"&&<>
      <label>Pressão anterior (PSI)<input type="number" min="0" max="9999.999" step="0.001" required disabled={enviando} value={antes} onChange={e=>setAntes(e.target.value)}/></label>
      <label>Pressão final (PSI)<input type="number" min="0.001" max="9999.999" step="0.001" required disabled={enviando} value={depois} onChange={e=>setDepois(e.target.value)}/></label>
    </>}
    <label className="fleet-form-full">{m?"Motivo":"Justificativa da decisão"}<input required maxLength={500} disabled={enviando} value={texto} onChange={e=>setTexto(e.target.value)}/></label>
    <div className="fleet-form-full stock-actions"><button className="fleet-action" disabled={enviando||!texto.trim()}>{enviando?"Registrando…":"Confirmar"}</button>
      <button type="button" className="fleet-secondary" disabled={enviando} onClick={fechar}>Voltar</button></div>
  </form>;
}
export default function CorrecoesEscopo({cliente,chave,usuario,consultar,modoReal=false,limite=20}){
  const [resultado,setResultado]=useState(null);
  const [versao,setVersao]=useState(0);
  const [editor,setEditor]=useState(null);
  const [selecao,setSelecao]=useState("");
  const [filtro,setFiltro]=useState("");
  const [mensagem,setMensagem]=useState("");
  const [paginas,setPaginas]=useState({offsetCorrecoes:0,offsetElegiveis:0,offsetMedicoes:0});
  function mudarPagina(campo,offset){
    setResultado(null);setEditor(null);setSelecao("");
    setPaginas(p=>({...p,[campo]:offset}));
  }
  function atualizar(salvo=false){
    setPaginas({offsetCorrecoes:0,offsetElegiveis:0,offsetMedicoes:0});
    setEditor(null);setSelecao("");setResultado(null);setMensagem(salvo?(modoReal?"Ação registrada no ambiente de teste.":"Ação registrada na demonstração."):"");setVersao(v=>v+1);
  }
  useEffect(()=>{
    let ativo=true;
    consultar(cliente,chave,{limite,...paginas}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return ()=>{ativo=false;};
  },[cliente,chave,versao,consultar,limite,paginas]);
  if(!resultado)return <p role="status">Carregando medições…</p>;
  if(resultado.erro)return <><p className="fleet-error" role="alert">Medições indisponíveis ou acesso não autorizado.</p><button type="button" className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
  const {perfil,correcoes,elegiveis,medicoes}=resultado.data;
  const medicao=elegiveis.find(m=>m.evento_id===selecao);
  const filtradas=correcoes.filter(r=>!filtro||r.estado===filtro);
  return <>
    <div className="fleet-toolbar"><div><h2>Correções de medições</h2><p className="fleet-muted">Original preservado; correção mediante decisão independente.</p></div>
      <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button></div>
    {mensagem&&<p role="status" className="fleet-muted">{mensagem}</p>}
    {modoReal&&<p className="fleet-muted">Indicadores e filtros da página atual, não totais do escopo.</p>}
    <div className="fleet-kpis stock-offset">{Object.entries(estadosCorrecao).map(([k,v])=><div className="fleet-kpi" key={k}><span>{v}</span><strong>{correcoes.filter(r=>r.estado===k).length}</strong></div>)}</div>
    {perfil==="operador"&&<div className="fleet-filters stock-offset">
      <label>Medição elegível<select disabled={!!editor} value={selecao} onChange={e=>setSelecao(e.target.value)}>
        <option value="">Selecione</option>{elegiveis.map(m=><option key={m.evento_id} value={m.evento_id}>Fogo {m.fogo} · {tipoNome(m.tipo)} · {valor(m.tipo,m.dados_originais)}</option>)}
      </select></label><button type="button" className="fleet-action" disabled={!medicao||!!editor} onClick={()=>setEditor({medicao})}>Solicitar correção</button>
    </div>}
    {modoReal&&<PaginacaoEscopo titulo="Medições elegíveis" offset={paginas.offsetElegiveis} limite={limite} quantidade={elegiveis.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetElegiveis",n)}/>}
    <div className="fleet-filters stock-offset"><label>Estado<select value={filtro} onChange={e=>setFiltro(e.target.value)}><option value="">Todos</option>{Object.entries(estadosCorrecao).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label></div>
    <div className="fleet-scroll stock-offset"><table className="fleet-table">
      <thead><tr>{["Fogo","Tipo","Original","Proposto","Estado","Motivo","Decisão","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{filtradas.map(r=><tr key={r.id}><td>{r.fogo}</td><td>{tipoNome(r.tipo)}</td><td>{valor(r.tipo,r.original)}</td><td>{valor(r.tipo,r.proposto)}</td><td>{estadosCorrecao[r.estado]}</td><td>{r.motivo}</td><td>{r.justificativa??"—"}</td>
        <td>{perfil==="supervisor"&&r.estado==="pendente"&&r.solicitante!==usuario&&<div className="stock-actions">
          <button type="button" className="fleet-action" disabled={!!editor} onClick={()=>setEditor({correcao:r,aprovar:true})}>Aprovar</button>
          <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({correcao:r,aprovar:false})}>Rejeitar</button>
        </div>}</td></tr>)}</tbody></table></div>
    {!filtradas.length&&<p className="fleet-muted">Nenhuma solicitação neste filtro.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Correções" offset={paginas.offsetCorrecoes} limite={limite} quantidade={correcoes.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetCorrecoes",n)}/>}
    {editor&&<Editor cliente={cliente} chave={chave} editor={editor} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
    <h2 className="stock-offset">Histórico de medições</h2>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Data","Tipo","Original","Valor efetivo","Correção"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{medicoes.map(m=><tr key={m.evento_id}><td>{new Date(m.ocorrido_em).toLocaleString("pt-BR")}</td><td>{tipoNome(m.tipo)}</td><td>{valor(m.tipo,m.dados_originais)}</td><td>{valor(m.tipo,m.dados_efetivos)}</td><td>{m.correcao_id?"Aprovada":"Sem correção"}</td></tr>)}</tbody></table></div>
    {modoReal&&<PaginacaoEscopo titulo="Histórico de medições" offset={paginas.offsetMedicoes} limite={limite} quantidade={medicoes.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetMedicoes",n)}/>}
  </>;
}
