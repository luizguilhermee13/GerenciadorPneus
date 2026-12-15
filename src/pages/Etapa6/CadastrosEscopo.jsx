import {useEffect,useRef,useState} from "react";
import {consultarCadastrosEscopo,cadastrarIndividualEscopo,editarCadastroEscopo} from "../../services/cadastrosEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";
function Editor({cliente,chave,tipo,registro,fechar,concluir}){
 const pneu=tipo==="pneus",editando=!!registro;
 const [campos,setCampos]=useState({identificador:registro?.fogo??registro?.prefixo??"",marca:registro?.marca??"",dot:registro?.dot??"0000",medida:registro?.medida??"",vida:registro?.vida??"NOVO",tipoVeiculo:registro?.tipo??"",ano:registro?.ano==null?"":String(registro.ano),motivo:""});
 const [ocupado,setOcupado]=useState(false),[erro,setErro]=useState("");
 const trava=useRef(false),anterior=useRef(null);
 function campo(k,v){setCampos(p=>({...p,[k]:v}));}
 async function salvar(e){
  e.preventDefault();if(trava.current)return;
  trava.current=true;setOcupado(true);setErro("");
  const assinatura=JSON.stringify(campos),id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
  anterior.current={assinatura,id};
  try{
   if(editando)await editarCadastroEscopo(cliente,chave,{...campos,id,tipo,alvo:registro.id,revisao:registro.revisao,motivo:campos.motivo});
   else await cadastrarIndividualEscopo(cliente,chave,{...campos,id,tipo});
   concluir(campos.identificador);
  }catch(err){setErro(err.message);}
  finally{trava.current=false;setOcupado(false);}
 }
 return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}><h2 className="fleet-form-full">{editando?"Editar cadastro":pneu?"Novo pneu":"Novo veículo"}</h2>
 {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
 <label>{pneu?"Número de fogo":"Prefixo"}<input aria-label={pneu?"Número de fogo":"Prefixo"} required maxLength={100} value={campos.identificador} disabled={ocupado||editando} onChange={e=>campo("identificador",e.target.value)}/></label>
 {pneu?<><label>Marca<input aria-label="Marca" maxLength={100} value={campos.marca} disabled={ocupado} onChange={e=>campo("marca",e.target.value)}/></label>
 <label>DOT<input aria-label="DOT" required pattern="[0-9]{4}" maxLength={4} value={campos.dot} disabled={ocupado} onChange={e=>campo("dot",e.target.value)}/></label>
 <label>Medida<input aria-label="Medida" maxLength={100} value={campos.medida} disabled={ocupado||editando} onChange={e=>campo("medida",e.target.value)}/></label>
 <label>Vida<input aria-label="Vida" maxLength={100} value={campos.vida} disabled={ocupado||editando} onChange={e=>campo("vida",e.target.value)}/></label></>:
 <><label>Tipo do veículo<input aria-label="Tipo do veículo" maxLength={100} value={campos.tipoVeiculo} disabled={ocupado} onChange={e=>campo("tipoVeiculo",e.target.value)}/></label>
 <label>Ano<input aria-label="Ano" type="number" min="1900" max="2100" step="1" value={campos.ano} disabled={ocupado} onChange={e=>campo("ano",e.target.value)}/></label></>}
 {editando&&<label className="fleet-form-full">Motivo da edição<input aria-label="Motivo da edição" required maxLength={500} value={campos.motivo} disabled={ocupado} onChange={e=>campo("motivo",e.target.value)}/></label>}
 <p className="fleet-muted fleet-form-full">{editando?"Edição descritiva auditada; identidade, localização, vida e medições são protegidas.":"Novo cadastro individual no escopo atual; pneus entram no estoque padrão e veículos como ativos."}</p>
 <div className="stock-actions fleet-form-full"><button className="fleet-action" disabled={ocupado}>Confirmar cadastro</button><button type="button" className="fleet-secondary" disabled={ocupado} onClick={fechar}>Voltar</button></div></form>;
}
export default function CadastrosEscopo({cliente,chave,tipo,limite=20}){
 const [resultado,setResultado]=useState(null),[offset,setOffset]=useState(0),[versao,setVersao]=useState(0),[busca,setBusca]=useState(""),[filtro,setFiltro]=useState(""),[editor,setEditor]=useState(null),[mensagem,setMensagem]=useState("");
 function carregar(){setResultado(null);setVersao(v=>v+1);}
 useEffect(()=>{let ativo=true;consultarCadastrosEscopo(cliente,chave,tipo,{busca:filtro,limite,offset}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});return()=>{ativo=false;};},[cliente,chave,tipo,limite,offset,filtro,versao]);
 if(!resultado)return <p role="status">Carregando cadastros…</p>;
 if(resultado.erro)return <><p role="alert">Cadastros indisponíveis ou acesso não autorizado.</p><button onClick={carregar}>Tentar novamente</button></>;
 const d=resultado.data,pneu=tipo==="pneus",op=d.perfil==="operador";
 const col=pneu?["Fogo","Marca","DOT","Medida","Vida","Posição","Situação"]:["Prefixo","Tipo","Ano","Situação"];
 return <><h2>{pneu?"Pneus no escopo":"Veículos no escopo"}</h2>{mensagem&&<p role="status">{mensagem}</p>}
 <form className="fleet-filters stock-offset" onSubmit={e=>{e.preventDefault();setOffset(0);setFiltro(busca.trim());carregar();}}><label>Buscar por {pneu?"fogo":"prefixo"}<input aria-label="Buscar cadastro" value={busca} maxLength={100} disabled={!!editor} onChange={e=>setBusca(e.target.value)}/></label><button className="fleet-secondary" disabled={!!editor}>Buscar</button></form>
 {op&&<button type="button" className="fleet-action" disabled={!!editor} onClick={()=>setEditor({novo:true})}>{pneu?"Novo pneu":"Novo veículo"}</button>}
 <div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{[...col,...(op?["Ações"]:[])].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead><tbody>{d.registros.map(r=><tr key={r.id}>{(pneu?[r.fogo,r.marca,r.dot,r.medida,r.vida,r.posicao,r.status]:[r.prefixo,r.tipo,r.ano,r.status]).map((v,i)=><td key={i}>{v??"—"}</td>)}{op&&<td><button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({registro:r})}>Editar</button></td>}</tr>)}</tbody></table></div>
 {!d.registros.length&&<p className="fleet-muted">Nenhum registro neste escopo.</p>}
 <PaginacaoEscopo titulo="Registros" offset={offset} limite={limite} quantidade={d.registros.length} bloqueado={!!editor} mudar={n=>{setOffset(n);carregar();}}/>
 {editor&&<Editor cliente={cliente} chave={chave} tipo={tipo} registro={editor.registro} fechar={()=>{setEditor(null);carregar();}} concluir={codigo=>{setEditor(null);setBusca(codigo);setFiltro(codigo);setOffset(0);setMensagem("Cadastro registrado.");carregar();}}/>}</>;
}
