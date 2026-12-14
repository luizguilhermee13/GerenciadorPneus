import {useEffect,useRef,useState} from "react";
import {consultarConferenciasEscopo,estimarConferenciaEscopo,registrarConferenciaEscopo,consultarCatalogosNotaEscopo,registrarNotaManualEscopo,validarNotaManual} from "../../services/registrosManuaisEscopo.js";
import {hoje,brl,centavosItem} from "../../services/valores.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";
function useRegistro(concluir){
 const [ocupado,setOcupado]=useState(false),[erro,setErro]=useState("");
 const trava=useRef(false),anterior=useRef(null);
 async function salvar(p,acao){
  if(trava.current)return;
  trava.current=true;setOcupado(true);setErro("");
  const assinatura=JSON.stringify(p),id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
  anterior.current={assinatura,id};
  try{await acao({...p,id});concluir();}
  catch(e){setErro(e.message);}
  finally{trava.current=false;setOcupado(false);}
 }
 return {ocupado,erro,salvar};
}
function EditorConferencia({cliente,chave,locais,fechar,concluir}){
 const [local,setLocal]=useState(""),[medida,setMedida]=useState(""),[obs,setObs]=useState(""),[linhas,setLinhas]=useState(null),[lendo,setLendo]=useState(false),[erroSaldo,setErroSaldo]=useState("");
 const {ocupado,erro,salvar}=useRegistro(concluir);
 const bloqueado=ocupado||lendo;
 async function carregar(){
  setLendo(true);setLinhas(null);setErroSaldo("");
  try{setLinhas((await estimarConferenciaEscopo(cliente,chave,local,medida)).map(r=>({...r,fisico:"",justificativa:""})));}
  catch(e){setErroSaldo(e.message);}
  finally{setLendo(false);}
 }
 function mudar(i,campo,valor){setLinhas(a=>a.map((r,j)=>i===j?{...r,[campo]:valor}:r));}
 const completas=linhas?.every(r=>/^\d{1,10}$/.test(r.fisico)&&Number(r.fisico)<=2147483647);
 return <form className="fleet-panel fleet-form stock-offset" onSubmit={e=>{e.preventDefault();if(completas)salvar({local,medida,observacao:obs,linhas:linhas.map(r=>({...r,fisico:Number(r.fisico)}))},p=>registrarConferenciaEscopo(cliente,chave,p));}}>
 <h2 className="fleet-form-full">Nova conferência</h2>
 {(erro||erroSaldo)&&<p role="alert" className="fleet-error fleet-form-full">{erro||erroSaldo}</p>}
 <label>Local<select aria-label="Local" required disabled={bloqueado} value={local} onChange={e=>{setLocal(e.target.value);setLinhas(null);}}><option value="">Selecione</option>{locais.map(l=><option key={l.nome}>{l.nome}</option>)}</select></label>
 <label>Medida<input aria-label="Medida" required maxLength={100} disabled={bloqueado} value={medida} onChange={e=>{setMedida(e.target.value);setLinhas(null);}}/></label>
 <button type="button" className="fleet-secondary" disabled={bloqueado||!local||!medida.trim()} onClick={carregar}>{lendo?"Consultando…":"Consultar saldo"}</button>
 {linhas&&<div className="fleet-form-full fleet-scroll"><table className="fleet-table"><thead><tr>{["Categoria","Sistema","Físico","Diferença","Justificativa"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead><tbody>{linhas.map((l,i)=><tr key={l.categoria}><td>{l.categoria}</td><td>{l.sistema}</td><td><input aria-label={"Físico "+l.categoria} type="number" min="0" max="2147483647" step="1" required disabled={bloqueado} value={l.fisico} onChange={e=>mudar(i,"fisico",e.target.value)}/></td><td>{l.fisico===""?"—":Number(l.fisico)-l.sistema}</td><td><input aria-label={"Justificativa "+l.categoria} maxLength={500} disabled={bloqueado} value={l.justificativa} onChange={e=>mudar(i,"justificativa",e.target.value)}/></td></tr>)}</tbody></table></div>}
 <label className="fleet-form-full">Observação<input maxLength={1000} disabled={bloqueado} value={obs} onChange={e=>setObs(e.target.value)}/></label>
 <p className="fleet-muted fleet-form-full">A conferência registra a contagem e não altera pneus. Divergências seguem para o fluxo de ajustes.</p>
 <div className="stock-actions fleet-form-full"><button className="fleet-action" disabled={bloqueado||!completas}>Confirmar conferência</button><button type="button" className="fleet-secondary" disabled={bloqueado} onClick={fechar}>Voltar</button></div></form>;
}
export function ConferenciasEscopo({cliente,chave,limite=20}){
 const [resultado,setResultado]=useState(null),[offset,setOffset]=useState(0),[offsetLocais,setOffsetLocais]=useState(0),[versao,setVersao]=useState(0),[editor,setEditor]=useState(false),[salvo,setSalvo]=useState(false);
 function atualizar(s=false){setResultado(null);setEditor(false);setSalvo(s);setVersao(v=>v+1);}
 useEffect(()=>{let ativo=true;consultarConferenciasEscopo(cliente,chave,{limite,offset,offsetLocais}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});return()=>{ativo=false;};},[cliente,chave,limite,offset,offsetLocais,versao]);
 if(!resultado)return <p role="status">Carregando conferências…</p>;
 if(resultado.erro)return <><p role="alert">Conferências indisponíveis ou acesso não autorizado.</p><button onClick={()=>atualizar()}>Tentar novamente</button></>;
 const d=resultado.data;
 return <><h2>Conferências de estoque</h2>{salvo&&<p role="status">Conferência registrada.</p>}
 <button type="button" className="fleet-secondary" disabled={editor} onClick={()=>atualizar()}>Atualizar conferências</button>
 {d.perfil==="operador"&&<><button type="button" className="fleet-action" disabled={editor||!d.locais.length} onClick={()=>setEditor(true)}>Nova conferência</button>
 <PaginacaoEscopo titulo="Locais" offset={offsetLocais} limite={limite} quantidade={d.locais.length} bloqueado={editor} mudar={n=>{setResultado(null);setOffsetLocais(n);}}/></>}
 <div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{["Local","Medida","Sistema","Físico","Diferença","Saldo atual"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead><tbody>{d.historico.map(h=><tr key={h.id}><td>{h.localizacao}</td><td>{h.medida}</td><td>{h.sistema}</td><td>{h.fisico}</td><td>{h.fisico-h.sistema}</td><td>{h.atualizada?"Atualizado":"Desatualizado"}</td></tr>)}</tbody></table></div>
 <PaginacaoEscopo titulo="Conferências" offset={offset} limite={limite} quantidade={d.historico.length} bloqueado={editor} mudar={n=>{setResultado(null);setOffset(n);}}/>
 {editor&&<EditorConferencia cliente={cliente} chave={chave} locais={d.locais} fechar={()=>setEditor(false)} concluir={()=>{setOffset(0);atualizar(true);}}/>}</>;
}
const itemVazio=()=>({categoria:"",descricao:"",quantidade:"1",unitario:""});
const parcelaVazia=()=>({vencimento:hoje(),valor:""});
function EditorNota({cliente,chave,catalogo,concluir}){
 const [cab,setCab]=useState({numero:"",serie:"",emissao:hoje(),fornecedor:"",condicao:"Prazo",observacao:"",total:""});
 const [itens,setItens]=useState([itemVazio()]),[parcelas,setParcelas]=useState([parcelaVazia()]);
 const {ocupado,erro,salvar}=useRegistro(concluir);
 const campo=(k,v)=>setCab(p=>({...p,[k]:v}));
 function editar(set,i,k,v){set(a=>a.map((r,j)=>i===j?{...r,[k]:v}:r));}
 const pedido={...cab,itens,parcelas};
 let problema="";try{validarNotaManual(pedido);}catch(e){problema=e.message;}
 const soma=itens.reduce((a,i)=>a+centavosItem(i.quantidade,i.unitario),0)/100;
 return <form className="fleet-panel fleet-form stock-offset" onSubmit={e=>{e.preventDefault();if(!problema)salvar(pedido,p=>registrarNotaManualEscopo(cliente,chave,p));}}>
 <h2 className="fleet-form-full">Lançar nota manual</h2>{erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
 <fieldset disabled={ocupado} className="fleet-form-full" style={{minWidth:0,border:0,padding:0,margin:0}}>
 <div className="fleet-form">
 <label>Número da nota<input aria-label="Número da nota" required maxLength={100} value={cab.numero} onChange={e=>campo("numero",e.target.value)}/></label>
 <label>Série<input maxLength={30} value={cab.serie} onChange={e=>campo("serie",e.target.value)}/></label>
 <label>Emissão<input type="date" required max={hoje()} value={cab.emissao} onChange={e=>campo("emissao",e.target.value)}/></label>
 <label>Fornecedor<select aria-label="Fornecedor" required value={cab.fornecedor} onChange={e=>campo("fornecedor",e.target.value)}><option value="">Selecione</option>{catalogo.fornecedores.map(f=><option key={f.id} value={f.id}>{f.nome}</option>)}</select></label>
 <label>Condição<input required maxLength={100} value={cab.condicao} onChange={e=>campo("condicao",e.target.value)}/></label>
 <label>Total da nota<input aria-label="Total da nota" type="number" min="0.01" step="0.01" required value={cab.total} onChange={e=>campo("total",e.target.value)}/></label>
 <label className="fleet-form-full">Observação<input maxLength={1000} value={cab.observacao} onChange={e=>campo("observacao",e.target.value)}/></label>
 </div>
 <h3>Itens</h3>
 {itens.map((i,n)=><div className="fleet-form stock-offset" key={n}>
 <label>Categoria {n+1}<select aria-label={"Categoria "+(n+1)} required value={i.categoria} onChange={e=>editar(setItens,n,"categoria",e.target.value)}><option value="">Selecione</option>{catalogo.categorias.map(c=><option key={c.id} value={c.id}>{c.nome}</option>)}</select></label>
 <label>Descrição {n+1}<input aria-label={"Descrição "+(n+1)} required maxLength={500} value={i.descricao} onChange={e=>editar(setItens,n,"descricao",e.target.value)}/></label>
 <label>Quantidade {n+1}<input aria-label={"Quantidade "+(n+1)} type="number" min="0.001" step="0.001" required value={i.quantidade} onChange={e=>editar(setItens,n,"quantidade",e.target.value)}/></label>
 <label>Unitário {n+1}<input aria-label={"Unitário "+(n+1)} type="number" min="0.0001" step="0.0001" required value={i.unitario} onChange={e=>editar(setItens,n,"unitario",e.target.value)}/></label>
 <button type="button" className="fleet-secondary" disabled={itens.length===1} onClick={()=>setItens(a=>a.filter((_,j)=>j!==n))}>Remover item {n+1}</button></div>)}
 <button type="button" className="fleet-secondary" disabled={itens.length>=500} onClick={()=>setItens(a=>[...a,itemVazio()])}>Adicionar item</button>
 <p>Total dos itens: {brl(soma)}</p>
 <h3>Parcelas</h3>
 {parcelas.map((p,n)=><div className="fleet-form stock-offset" key={n}><label>Vencimento {n+1}<input aria-label={"Vencimento "+(n+1)} type="date" min={cab.emissao} required value={p.vencimento} onChange={e=>editar(setParcelas,n,"vencimento",e.target.value)}/></label><label>Valor da parcela {n+1}<input aria-label={"Valor da parcela "+(n+1)} type="number" min="0.01" step="0.01" required value={p.valor} onChange={e=>editar(setParcelas,n,"valor",e.target.value)}/></label><button type="button" className="fleet-secondary" disabled={parcelas.length===1} onClick={()=>setParcelas(a=>a.filter((_,j)=>j!==n))}>Remover parcela {n+1}</button></div>)}
 <button type="button" className="fleet-secondary" disabled={parcelas.length>=120} onClick={()=>setParcelas(a=>[...a,parcelaVazia()])}>Adicionar parcela</button>
 </fieldset>
 <p className="fleet-muted fleet-form-full">{problema||"Totais conferidos. A API valida o catálogo e a nota antes de gravar."}</p>
 <button className="fleet-action" disabled={ocupado||!!problema}>Confirmar nota</button>
 </form>;
}
export function NotasManuaisEscopo({cliente,chave,limite=20}){
 const [resultado,setResultado]=useState(null),[versao,setVersao]=useState(0),[salvo,setSalvo]=useState(false),[editor,setEditor]=useState(false),[offsets,setOffsets]=useState({offsetFornecedores:0,offsetCategorias:0});
 function atualizar(s=false){setResultado(null);setEditor(false);setSalvo(s);setVersao(v=>v+1);}
 useEffect(()=>{let ativo=true;consultarCatalogosNotaEscopo(cliente,chave,{limite,...offsets}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});return()=>{ativo=false;};},[cliente,chave,limite,offsets,versao]);
 if(!resultado)return <p role="status">Carregando catálogos…</p>;
 if(resultado.erro)return <><p role="alert">Catálogos indisponíveis ou acesso não autorizado.</p><button onClick={()=>atualizar()}>Tentar novamente</button></>;
 const d=resultado.data;
 return <><h2>Notas financeiras manuais</h2><p className="fleet-muted">Notas avulsas, sem vínculo a coleta nesta interface. Consulte as notas lançadas nos relatórios de custos e parcelas.</p>
 {salvo&&<p role="status">Nota registrada.</p>}
 {!editor&&<><PaginacaoEscopo titulo="Fornecedores" offset={offsets.offsetFornecedores} limite={limite} quantidade={d.fornecedores.length} mudar={n=>{setResultado(null);setOffsets(p=>({...p,offsetFornecedores:n}));}}/><PaginacaoEscopo titulo="Categorias" offset={offsets.offsetCategorias} limite={limite} quantidade={d.categorias.length} mudar={n=>{setResultado(null);setOffsets(p=>({...p,offsetCategorias:n}));}}/>
 <button type="button" className="fleet-action" disabled={!d.fornecedores.length||!d.categorias.length} onClick={()=>setEditor(true)}>Nova nota</button></>}
 {editor&&<EditorNota cliente={cliente} chave={chave} catalogo={d} concluir={()=>atualizar(true)}/>}</>;
}
