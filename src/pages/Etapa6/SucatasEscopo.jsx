import { useEffect, useRef, useState } from "react";
import { acoesFicha, acoesSucata,  decidirSucataEscopo, estadosSucata } from "../../services/sucatasEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";

function Formulario({cliente,chave,acao,ficha,fogo,motivos,fechar,concluir}){
  const [motivo,setMotivo]=useState("");
  const [observacao,setObservacao]=useState("");
  const [enviando,setEnviando]=useState(false);
  const [erro,setErro]=useState("");
  const trava=useRef(false);
  const anterior=useRef(null);
  async function salvar(e){
    e.preventDefault();
    if(trava.current) return;
    trava.current=true;
    setEnviando(true);
    setErro("");
    try{
      const campos={fogo,acao,ficha:ficha?.id??null,motivo:acao==="aprovar"?motivo:null,observacao:observacao.trim()};
      const assinatura=JSON.stringify(campos);
      const id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
      anterior.current={assinatura,id};
      await decidirSucataEscopo(cliente,chave,{...campos,id});
      concluir();
    }catch(e){setErro(e.message);}
    finally{trava.current=false;setEnviando(false);}
  }
  return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
    <h2 className="fleet-form-full">{acoesSucata[acao]} · Fogo {fogo}</h2>
    {acao==="baixar" && <p className="fleet-warning fleet-form-full">A baixa é definitiva neste fluxo. Confirme a verificação física antes de prosseguir.</p>}
    {erro && <p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
    {acao==="aprovar" && <label>Motivo de sucateamento
      <select required value={motivo} onChange={e=>setMotivo(e.target.value)} disabled={enviando}>
        <option value="">Selecione</option>
        {motivos.map(m=><option key={m.codigo} value={m.codigo}>{m.descricao}</option>)}
      </select>
    </label>}
    <label className="fleet-form-full">Justificativa
      <input required maxLength={500} value={observacao} onChange={e=>setObservacao(e.target.value)} disabled={enviando}/>
    </label>
    <div className="fleet-form-full stock-actions">
      <button className="fleet-action" disabled={enviando||!observacao.trim()||(acao==="aprovar"&&!motivo)}>{enviando?"Registrando…":"Confirmar"}</button>
      <button type="button" className="fleet-secondary" disabled={enviando} onClick={fechar}>Voltar</button>
    </div>
  </form>;
}

export default function SucatasEscopo({cliente,chave,usuario,consultar,modoReal=false,limite=20}){
  const [resultado,setResultado]=useState(null);
  const [versao,setVersao]=useState(0);
  const [fogo,setFogo]=useState("");
  const [editor,setEditor]=useState(null);
  const [filtro,setFiltro]=useState("");
  const [mensagem,setMensagem]=useState("");
  const [paginas,setPaginas]=useState({offsetFichas:0,offsetElegiveis:0,offsetMotivos:0});
  function mudarPagina(campo,offset){
    setResultado(null);setEditor(null);setFogo("");
    setPaginas(p=>({...p,[campo]:offset}));
  }
  function atualizar(salvo=false){
    setPaginas({offsetFichas:0,offsetElegiveis:0,offsetMotivos:0});
    setEditor(null);
    setFogo("");
    setResultado(null);
    setMensagem(salvo?(modoReal?"Ação registrada no ambiente de teste.":"Ação registrada na demonstração."):"");
    setVersao(v=>v+1);
  }
  useEffect(()=>{
    let ativo=true;
    consultar(cliente,chave,{limite,...paginas}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return ()=>{ativo=false;};
  },[cliente,chave,versao,consultar,limite,paginas]);
  if(!resultado)return <p role="status">Carregando fila…</p>;
  if(resultado.erro)return <><p role="alert" className="fleet-error">Fila indisponível ou acesso não autorizado.</p><button type="button" className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
  const {perfil,fichas,elegiveis,motivos}=resultado.data;
  const filtradas=fichas.filter(f=>!filtro||f.estado===filtro);
  return <>
    <div className="fleet-toolbar"><div><h2>Sucateamento · Aprovações</h2><p className="fleet-muted">Solicitação, decisão independente e baixa. {modoReal?"API de testes.":"Dados fictícios."}</p></div>
      <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button>
    </div>
    {mensagem&&<p role="status" className="fleet-muted">{mensagem}</p>}
    {modoReal&&<p className="fleet-muted">Indicadores e filtros da página atual, não totais do escopo.</p>}
    <div className="fleet-kpis stock-offset">
      {Object.entries(estadosSucata).map(([estado,nome])=><div className="fleet-kpi" key={estado}><span>{nome}</span><strong>{fichas.filter(f=>f.estado===estado).length}</strong></div>)}
    </div>
    {perfil==="operador"&&<div className="fleet-filters stock-offset">
      <label>Pneu disponível para análise
        <select value={fogo} disabled={!!editor} onChange={e=>setFogo(e.target.value)}>
          <option value="">Selecione o pneu</option>
          {elegiveis.map(p=><option key={p.fogo} value={p.fogo}>{p.fogo} · {p.vida}</option>)}
        </select>
      </label>
      <button type="button" className="fleet-action" disabled={!fogo||!!editor} onClick={()=>setEditor({acao:"analise",fogo,ficha:null})}>Solicitar análise</button>
    </div>}
    {modoReal&&<PaginacaoEscopo titulo="Pneus elegíveis" offset={paginas.offsetElegiveis} limite={limite} quantidade={elegiveis.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetElegiveis",n)}/>}
    {modoReal&&<PaginacaoEscopo titulo="Motivos" offset={paginas.offsetMotivos} limite={limite} quantidade={motivos.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetMotivos",n)}/>}
    <div className="fleet-filters stock-offset"><label>Estado da ficha
      <select value={filtro} onChange={e=>setFiltro(e.target.value)}>
        <option value="">Todos</option>{Object.entries(estadosSucata).map(([k,v])=><option key={k} value={k}>{v}</option>)}
      </select></label></div>
    <div className="fleet-scroll stock-offset"><table className="fleet-table">
      <thead><tr>{["Fogo","Estado","Solicitação","Última justificativa","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead>
      <tbody>{filtradas.map(f=><tr key={f.id}><td>{f.fogo}</td><td>{estadosSucata[f.estado]}</td><td>{f.observacao}</td><td>{f.ultima_justificativa??"—"}</td>
        <td><div className="stock-actions">{acoesFicha(perfil,usuario,f).map(acao=><button type="button" key={acao} disabled={!!editor} className="fleet-secondary" onClick={()=>setEditor({acao,fogo:f.fogo,ficha:f})}>{acoesSucata[acao]}</button>)}</div></td></tr>)}</tbody>
    </table></div>
    {!filtradas.length&&<p className="fleet-muted">Nenhuma ficha neste filtro.</p>}
    {modoReal&&<PaginacaoEscopo titulo="Fichas" offset={paginas.offsetFichas} limite={limite} quantidade={fichas.length} bloqueado={!!editor} mudar={n=>mudarPagina("offsetFichas",n)}/>}
    {editor&&<Formulario cliente={cliente} chave={chave} {...editor} motivos={motivos} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
  </>;
}
