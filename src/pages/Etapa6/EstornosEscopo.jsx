import { useEffect,useRef,useState } from "react";
import { solicitarEstornoEscopo,decidirEstornoEscopo,pagarParcelaEscopo,hojeOperacional } from "../../services/estornosEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";
const moeda=v=>Number(v).toLocaleString("pt-BR",{style:"currency",currency:"BRL"});
const estados={pendente:"Pendente",aprovado:"Aprovado",rejeitado:"Rejeitado"};
function Editor({cliente,chave,editor,fechar,concluir,modoReal}){
  const [texto,setTexto]=useState("");
  const [data,setData]=useState(hojeOperacional);
  const [erro,setErro]=useState("");
  const [enviando,setEnviando]=useState(false);
  const trava=useRef(false),anterior=useRef(null);
  const pagamento=editor.pagamento,parcela=editor.parcela,r=editor.estorno;
  async function salvar(e){
    e.preventDefault();
    if(trava.current)return;
    trava.current=true;setEnviando(true);setErro("");
    try{
      if(r)await decidirEstornoEscopo(cliente,chave,{id:r.id,aprovar:editor.aprovar,justificativa:texto});
      else{
        const campos=pagamento?{pagamento:pagamento.pagamento_id,motivo:texto.trim()}:{parcela:parcela.id,data};
        const assinatura=JSON.stringify(campos);
        const id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
        anterior.current={assinatura,id};
        if(pagamento)await solicitarEstornoEscopo(cliente,chave,{...campos,id});
        else await pagarParcelaEscopo(cliente,chave,{...campos,id});
      }
      concluir();
    }catch(e){setErro(e.message);}
    finally{trava.current=false;setEnviando(false);}
  }
  return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
    <h2 className="fleet-form-full">{pagamento?"Solicitar estorno":parcela?"Registrar quitação":editor.aprovar?"Aprovar estorno":"Rejeitar estorno"} · {moeda(pagamento?.valor??parcela?.valor??r?.antes.valor)}</h2>
    <p className="fleet-warning fleet-form-full">{modoReal?"Registro no ambiente de teste.":"Simulação de registro financeiro."} Nenhuma movimentação bancária.</p>
    {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
    {parcela?<label>Data de pagamento<input type="date" required min={modoReal?undefined:"2026-12-01"} max={hojeOperacional()} value={data} disabled={enviando} onChange={e=>setData(e.target.value)}/></label>:
      <label className="fleet-form-full">{pagamento?"Motivo do estorno":"Justificativa da decisão"}<input required maxLength={500} value={texto} disabled={enviando} onChange={e=>setTexto(e.target.value)}/></label>}
    <div className="fleet-form-full stock-actions"><button className="fleet-action" disabled={enviando||!(parcela?data:texto.trim())}>{enviando?"Registrando…":"Confirmar"}</button>
      <button type="button" className="fleet-secondary" disabled={enviando} onClick={fechar}>Voltar</button></div>
  </form>;
}
export default function EstornosEscopo({cliente,chave,usuario,consultar,modoReal=false,limite=20,nomeUsuario}){
  const [resultado,setResultado]=useState(null),[versao,setVersao]=useState(0),[editor,setEditor]=useState(null),[filtro,setFiltro]=useState(""),[mensagem,setMensagem]=useState("");
  const [paginas,setPaginas]=useState({offsetEstornos:0,offsetPagamentos:0,offsetParcelas:0});
  function mudarPagina(campo,offset){
    setResultado(null);setEditor(null);
    setPaginas(p=>({...p,[campo]:offset}));
  }
  function atualizar(salvo=false){
    setPaginas({offsetEstornos:0,offsetPagamentos:0,offsetParcelas:0});setEditor(null);setResultado(null);setMensagem(salvo?(modoReal?"Ação registrada no ambiente de teste.":"Ação registrada na demonstração."):"");setVersao(v=>v+1);}
  useEffect(()=>{
    let ativo=true;
    consultar(cliente,chave,{limite,...paginas}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return ()=>{ativo=false;};
  },[cliente,chave,versao,consultar,limite,paginas]);
  if(!resultado)return <p role="status">Carregando pagamentos…</p>;
  if(resultado.erro)return <><p className="fleet-error" role="alert">Financeiro indisponível ou acesso não autorizado.</p><button type="button" className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
  const {estornos,parcelas,pagamentos,resumo}=resultado.data,eu=usuario;
  const filtrados=estornos.filter(r=>!filtro||r.estado===filtro);
  return <>
    <div className="fleet-toolbar"><div><h2>Estornos financeiros</h2><p className="fleet-muted">Reversão do registro de quitação com decisão independente.</p></div>
      <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button></div>
    {mensagem&&<p role="status" className="fleet-muted">{mensagem}</p>}
    <div className="fleet-kpis stock-offset"><div className="fleet-kpi"><span>{modoReal?"Lançamentos do mês":"Lançamentos demonstrativos"}</span><strong>{moeda(resumo.mes)}</strong></div>
      <div className="fleet-kpi"><span>Parcelas em aberto</span><strong>{moeda(resumo.aberto)}</strong></div>
      <div className="fleet-kpi"><span>Estornos pendentes{modoReal?" nesta página":""}</span><strong>{estornos.filter(r=>r.estado==="pendente").length}</strong></div></div>
    <h2 className="stock-offset">Pagamentos ativos</h2>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Parcela","Valor","Data","Responsável","Ação"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{pagamentos.map(p=><tr key={p.pagamento_id}><td>{p.parcela_id.slice(-4)}</td><td>{moeda(p.valor)}</td><td>{p.pago_em}</td><td>{nomeUsuario(p.pago_por)}</td><td>
        <button type="button" className="fleet-secondary" disabled={!!editor||p.estorno_pendente} onClick={()=>setEditor({pagamento:p})}>{p.estorno_pendente?"Estorno pendente":"Solicitar estorno"}</button>
      </td></tr>)}</tbody></table></div>
    {!pagamentos.length&&<p className="fleet-muted">Nenhum pagamento ativo.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Pagamentos" offset={paginas.offsetPagamentos} limite={limite} quantidade={pagamentos.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetPagamentos",n)}/>}
    <h2 className="stock-offset">Solicitações e histórico</h2>
    <div className="fleet-filters"><label>Estado<select value={filtro} onChange={e=>setFiltro(e.target.value)}><option value="">Todos</option>{Object.entries(estados).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label></div>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Parcela","Valor","Estado","Solicitante","Motivo","Decisão","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{filtrados.map(r=><tr key={r.id}><td>{r.parcela_id.slice(-4)}</td><td>{moeda(r.antes.valor)}</td><td>{estados[r.estado]}</td><td>{nomeUsuario(r.solicitante)}</td><td>{r.motivo}</td><td>{r.justificativa??"—"}</td><td>
        {r.estado==="pendente"&&![r.solicitante,r.pagador].includes(eu)?<div className="stock-actions">
          <button type="button" className="fleet-action" disabled={!!editor} onClick={()=>setEditor({estorno:r,aprovar:true})}>Aprovar</button>
          <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({estorno:r,aprovar:false})}>Rejeitar</button>
        </div>:r.estado==="pendente"?"Requer outro financeiro":"Encerrado"}
      </td></tr>)}</tbody></table></div>
    {!filtrados.length&&<p className="fleet-muted">Nenhuma solicitação neste filtro.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Estornos" offset={paginas.offsetEstornos} limite={limite} quantidade={estornos.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetEstornos",n)}/>}
    <h2 className="stock-offset">Parcelas em aberto</h2>
    <div className="fleet-scroll"><table className="fleet-table"><thead><tr><th scope="col">Parcela</th><th scope="col">Valor</th><th scope="col">Ação</th></tr></thead><tbody>
      {parcelas.filter(p=>!p.pago_em).map(p=><tr key={p.id}><td>{p.id.slice(-4)}</td><td>{moeda(p.valor)}</td><td><button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({parcela:p})}>Registrar quitação</button></td></tr>)}
    </tbody></table></div>
    {modoReal&&<PaginacaoEscopo titulo="Parcelas" offset={paginas.offsetParcelas} limite={limite} quantidade={parcelas.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetParcelas",n)}/>}
    {editor&&<Editor modoReal={modoReal} cliente={cliente} chave={chave} editor={editor} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
  </>;
}
