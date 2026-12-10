import { useEffect,useRef,useState } from "react";
import { consultarAjustesDemo,solicitarAjusteEscopo,decidirAjusteEscopo } from "../../services/ajustesEscopo.js";
import { usuarioDemo } from "../../preview/escoposDemo.js";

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
export default function AjustesEscopo({cliente,chave,identidade}){
  const [resultado,setResultado]=useState(null);
  const [versao,setVersao]=useState(0);
  const [selecao,setSelecao]=useState("");
  const [editor,setEditor]=useState(null);
  const [filtro,setFiltro]=useState("");
  const [mensagem,setMensagem]=useState("");
  function atualizar(salvo=false){
    setEditor(null);setSelecao("");setResultado(null);
    setMensagem(salvo?"Ação registrada na demonstração.":"");setVersao(v=>v+1);
  }
  useEffect(()=>{
    let ativo=true;
    consultarAjustesDemo(cliente,chave).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return ()=>{ativo=false;};
  },[cliente,chave,versao]);
  if(!resultado)return <p role="status">Carregando ajustes…</p>;
  if(resultado.erro)return <p role="alert" className="fleet-error">Ajustes indisponíveis ou acesso não autorizado.</p>;
  const {perfil,ajustes,conferencias,elegiveis}=resultado.data;
  const escolha=elegiveis.find(p=>JSON.stringify(p)===selecao);
  const filtrados=ajustes.filter(r=>!filtro||r.estado===filtro);
  return <>
    <div className="fleet-toolbar"><div><h2>Ajustes de estoque</h2><p className="fleet-muted">Correção de localização no mesmo escopo, sustentada por conferência física fictícia.</p></div>
      <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button></div>
    {mensagem&&<p role="status" className="fleet-muted">{mensagem}</p>}
    <div className="fleet-kpis stock-offset">{Object.entries(estados).map(([k,v])=><div className="fleet-kpi" key={k}><span>{v}</span><strong>{ajustes.filter(r=>r.estado===k).length}</strong></div>)}</div>
    <h2 className="stock-offset">Conferências de referência</h2>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Local","Medida","Sistema original","Físico","Diferença","Saldo atual","Validade"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{conferencias.map(c=><tr key={c.id}><td>{c.localizacao}</td><td>{c.medida}</td><td>{c.sistema}</td><td>{c.fisico}</td><td>{c.fisico-c.sistema}</td><td>{c.saldo_atual}</td><td>{c.saldo_atual!==c.sistema?"Desatualizada":c.fisico===c.sistema?"Sem divergência":"Com divergência"}</td></tr>)}</tbody></table></div>
    {!conferencias.length&&<p className="fleet-muted">Nenhuma conferência neste escopo.</p>}
    {perfil==="operador"&&<div className="fleet-filters stock-offset">
      <label>Ajuste elegível<select value={selecao} disabled={!!editor} onChange={e=>setSelecao(e.target.value)}>
        <option value="">Selecione o pneu e destino</option>{elegiveis.map(p=><option key={JSON.stringify(p)} value={JSON.stringify(p)}>Fogo {p.fogo} · {p.origem} → {p.destino}</option>)}
      </select></label><button type="button" className="fleet-action" disabled={!escolha||!!editor} onClick={()=>setEditor({escolha})}>Solicitar ajuste</button>
    </div>}
    <div className="fleet-filters stock-offset"><label>Estado<select value={filtro} onChange={e=>setFiltro(e.target.value)}><option value="">Todos</option>{Object.entries(estados).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label></div>
    <div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{["Fogo","Origem","Destino","Estado","Motivo","Decisão","Local após ajuste","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{filtrados.map(r=><tr key={r.id}><td>{r.fogo}</td><td>{r.origem}</td><td>{r.destino}</td><td>{estados[r.estado]}</td><td>{r.motivo}</td><td>{r.justificativa_decisao??"—"}</td><td>{r.depois?.localizacao??r.depois?.posicao??"—"}</td>
      <td>{perfil==="supervisor"&&r.estado==="pendente"&&r.solicitante!==usuarioDemo(identidade)&&<div className="stock-actions">
        <button type="button" className="fleet-action" disabled={!!editor} onClick={()=>setEditor({ajuste:r,aprovar:true})}>Aprovar</button>
        <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({ajuste:r,aprovar:false})}>Rejeitar</button>
      </div>}</td></tr>)}</tbody></table></div>
    {!filtrados.length&&<p className="fleet-muted">Nenhum ajuste neste filtro.</p>}
    {editor&&<Editor cliente={cliente} chave={chave} editor={editor} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
  </>;
}
