import {useEffect,useRef,useState} from "react";
import {consultarOperacoesEscopo,registrarOperacaoEscopo,posicoesFrota} from "../../services/operacoesEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";
const acoes={instalacao:"Montar pneu",retirada:"Desmontar pneu",sulco:"Registrar sulco",calibragem:"Registrar calibragem",core:"Classificar CORE"};
function Editor({cliente,chave,dados,acao,montagem,fechar,concluir}){
 const [fogo,setFogo]=useState(""),[carro,setCarro]=useState(""),[posicao,setPosicao]=useState(""),[destino,setDestino]=useState(""),[mm,setMm]=useState(""),[km,setKm]=useState(""),[antes,setAntes]=useState(""),[depois,setDepois]=useState(""),[core,setCore]=useState(String(montagem?.core??false)),[obs,setObs]=useState("");
 const [ocupado,setOcupado]=useState(false),[erro,setErro]=useState("");
 const trava=useRef(false);
 const montagemNova=acao==="instalacao";
 async function salvar(e){
  e.preventDefault();if(trava.current||erro)return;
  trava.current=true;setOcupado(true);
  const payload=montagemNova?{}:acao==="retirada"?{destino}:acao==="sulco"?{mm:Number(mm),...(km!==""?{km:Number(km)}:{})}:acao==="calibragem"?{antes:Number(antes),depois:Number(depois)}:{core:core==="true"};
  try{await registrarOperacaoEscopo(cliente,chave,{tipo:acao,fogo:montagemNova?fogo:montagem.fogo,carro:montagemNova?carro:montagem.carro_id,posicao:montagemNova?posicao:montagem.posicao,dados:payload,observacao:obs});concluir();}
  catch(e){setErro(e.message);}
  finally{trava.current=false;setOcupado(false);}
 }
 return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
 <h2 className="fleet-form-full">{acoes[acao]}</h2>
 {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
 {montagemNova?<><label>Pneu<select aria-label="Pneu" required value={fogo} onChange={e=>setFogo(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{dados.pneus.map(p=><option key={p.uid} value={p.fogo}>{p.fogo}</option>)}</select></label>
 <label>Veículo<select aria-label="Veículo" required value={carro} onChange={e=>setCarro(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{dados.veiculos.filter(v=>v.status==="ATIVO").map(v=><option key={v.id} value={v.id}>{v.prefixo??v.id}</option>)}</select></label>
 <label>Posição<select aria-label="Posição" required value={posicao} onChange={e=>setPosicao(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{posicoesFrota.map(p=><option key={p}>{p}</option>)}</select></label></>:<p className="fleet-form-full">Fogo {montagem.fogo} · veículo {montagem.prefixo??montagem.carro_id} · posição {montagem.posicao}</p>}
 {acao==="retirada"&&<label>Local de destino<select aria-label="Local de destino" required value={destino} onChange={e=>setDestino(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{dados.locais.map(l=><option key={l.nome}>{l.nome}</option>)}</select></label>}
 {acao==="sulco"&&<><label>Sulco (mm)<input aria-label="Sulco (mm)" type="number" min="0" step="0.001" required value={mm} onChange={e=>setMm(e.target.value)} disabled={ocupado}/></label><label>Quilometragem<input type="number" min="0" step="0.001" value={km} onChange={e=>setKm(e.target.value)} disabled={ocupado}/></label></>}
 {acao==="calibragem"&&<><label>Pressão anterior (PSI)<input aria-label="Pressão anterior (PSI)" type="number" required min="0" step="0.001" value={antes} onChange={e=>setAntes(e.target.value)} disabled={ocupado}/></label><label>Pressão atual (PSI)<input aria-label="Pressão atual (PSI)" type="number" required min="0.001" step="0.001" value={depois} onChange={e=>setDepois(e.target.value)} disabled={ocupado}/></label></>}
 {acao==="core"&&<label>CORE<select aria-label="CORE" value={core} onChange={e=>setCore(e.target.value)} disabled={ocupado}><option value="true">Sim</option><option value="false">Não</option></select></label>}
 <label className="fleet-form-full">Observação<input maxLength={500} value={obs} onChange={e=>setObs(e.target.value)} disabled={ocupado}/></label>
 <div className="stock-actions fleet-form-full"><button className="fleet-action" disabled={ocupado||!!erro}>{ocupado?"Registrando…":"Confirmar operação"}</button><button type="button" className="fleet-secondary" disabled={ocupado} onClick={fechar}>{erro?"Recarregar e conferir":"Cancelar"}</button></div>
 </form>;
}
export default function OperacoesEscopo({cliente,chave,limite=20}){
 const inicial={offsetMontagens:0,offsetPneus:0,offsetVeiculos:0,offsetLocais:0};
 const [paginas,setPaginas]=useState(inicial),[resultado,setResultado]=useState(null),[versao,setVersao]=useState(0),[editor,setEditor]=useState(null),[mensagem,setMensagem]=useState("");
 function atualizar(salvo=false){setResultado(null);setEditor(null);setPaginas(inicial);setVersao(v=>v+1);setMensagem(salvo?"Operação registrada no ambiente de teste.":"");}
 useEffect(()=>{let ativo=true;consultarOperacoesEscopo(cliente,chave,{limite,...paginas}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});return()=>{ativo=false;};},[cliente,chave,limite,paginas,versao]);
 if(!resultado)return <p role="status">Carregando montagens…</p>;
 if(resultado.erro)return <><p role="alert" className="fleet-error">Consulta indisponível ou acesso não autorizado.</p><button className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
 const d=resultado.data,op=d.perfil==="operador";
 const pag=(titulo,campo,lista)=><PaginacaoEscopo titulo={titulo} offset={paginas[campo]} limite={limite} quantidade={lista.length} bloqueado={!!editor} mudar={n=>{setResultado(null);setPaginas(p=>({...p,[campo]:n}));}}/>;
 return <><h2>Operações de pneus</h2><p className="fleet-muted">Montagens confirmadas no escopo. Estoque padrão para montagem; o servidor valida a posição e a disponibilidade. Consulte o histórico após cada operação.</p>
 {mensagem&&<p role="status">{mensagem}</p>}
 <button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar montagens</button>
 {op&&<><button type="button" className="fleet-action" disabled={!!editor||!d.pneus.length||!d.veiculos.some(v=>v.status==="ATIVO")} onClick={()=>setEditor({acao:"instalacao"})}>Nova montagem</button>
 {pag("Pneus disponíveis","offsetPneus",d.pneus)}{pag("Veículos","offsetVeiculos",d.veiculos)}{pag("Locais de retirada","offsetLocais",d.locais)}</>}
 <div className="fleet-scroll stock-offset"><table className="fleet-table"><thead><tr>{["Fogo","Veículo","Posição","Sulco","CORE","Ações"].map(c=><th key={c} scope="col">{c}</th>)}</tr></thead><tbody>{d.montagens.map(m=><tr key={m.uid}><td>{m.fogo}</td><td>{m.prefixo??m.carro_id}</td><td>{m.posicao}</td><td>{m.sulco??"—"}</td><td>{m.core?"Sim":"Não"}</td><td>{op?["retirada","sulco","calibragem","core"].map(a=><button type="button" key={a} className="fleet-secondary" disabled={!!editor||(a==="retirada"&&!d.locais.length)} onClick={()=>setEditor({acao:a,montagem:m})}>{acoes[a]}</button>):"Consulta"}</td></tr>)}</tbody></table></div>
 {!d.montagens.length&&<p>Nenhuma montagem neste escopo.</p>}{pag("Montagens","offsetMontagens",d.montagens)}
 {editor&&<Editor cliente={cliente} chave={chave} dados={d} {...editor} fechar={()=>atualizar()} concluir={()=>atualizar(true)}/>}</>;
}
