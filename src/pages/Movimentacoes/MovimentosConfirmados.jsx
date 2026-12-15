import {useEffect,useRef,useState} from "react";
import {Link} from "react-router-dom";
import {supabase} from "../../services/supabaseClient";
import {todas,aviso} from "../../services/financeiroDados";
import {montarMovimento,posicoes,tipos} from "../../services/movimentoConfirmado.js";

const inicial={tipo:"confirmacao",carro:"",posicao:"",garagem:"",mm:"",observacao:"",confirmado:false};
const camposPneu='uid,"Emp","Nr Pneu",marca,medida,posicao,garagem,status_pneu,sulco_atual';
const nomePneu=p=>p.Emp+" / "+p["Nr Pneu"];
export default function MovimentosConfirmados({operador}){
 const [empresa,setEmpresa]=useState(""),[fogo,setFogo]=useState(""),[pneu,setPneu]=useState(null),[montagem,setMontagem]=useState(null);
 const [carros,setCarros]=useState([]),[garagens,setGaragens]=useState([]),[eventos,setEventos]=useState(null),[filtro,setFiltro]=useState(""),[pagina,setPagina]=useState(0),[versao,setVersao]=useState(0);
 const [form,setForm]=useState(inicial),[ocupado,setOcupado]=useState(false),[erro,setErro]=useState(""),[erroBase,setErroBase]=useState(""),[mensagem,setMensagem]=useState("");
 const trava=useRef(false),pedido=useRef(null);
 const chave=[pagina,filtro,versao].join(":");
 useEffect(()=>{
  let ativo=true;
  Promise.all([todas("carros","id,numero_carro,garagem_nome,status"),todas("garagens","id,nome")]).then(([c,g])=>{if(ativo){setCarros(c);setGaragens(g);}}).catch(e=>{if(ativo)setErroBase(aviso(e));});
  return()=>{ativo=false;};
 },[]);
 useEffect(()=>{
  let ativo=true;
  async function carregar(){
   try{
    let q=supabase.from("pneu_eventos").select("*",{count:"exact"}).order("ocorrido_em",{ascending:false}).order("id").range(pagina*20,pagina*20+19);
    if(filtro)q=q.eq("pneu_uid",filtro);
    const {data,error,count}=await q;
    if(error)throw error;
    if(ativo)setEventos({chave,dados:data??[],total:count??0});
   }catch(e){if(ativo)setEventos({chave,erro:aviso(e)});}
  }
  carregar();return()=>{ativo=false;};
 },[pagina,filtro,versao,chave]);
 async function executar(acao){
  if(trava.current)return;
  trava.current=true;setOcupado(true);setErro("");setMensagem("");
  try{await acao();}catch(e){setErro(aviso(e));}finally{trava.current=false;setOcupado(false);}
 }
 async function lerPneu(e,f){
  const p=await supabase.from("pneus").select(camposPneu).eq("Emp",e).eq("Nr Pneu",f).maybeSingle();
  if(p.error)throw p.error;
  if(!p.data)throw Error("Pneu não encontrado.");
  const m=await supabase.from("pneu_montagens").select("*").eq("pneu_uid",p.data.uid).maybeSingle();
  if(m.error)throw m.error;
  setPneu(p.data);setMontagem(m.data);
  setForm({...inicial,tipo:m.data?"retirada":p.data.posicao==="ESTOQUE"?"instalacao":"confirmacao",carro:m.data?.carro_id??"",posicao:m.data?.posicao??(posicoes.includes(p.data.posicao)?p.data.posicao:"")});
  setFiltro(p.data.uid);setPagina(0);setVersao(v=>v+1);
 }
 function buscar(e){e.preventDefault();executar(async()=>{if(pedido.current)throw Error("Resolva o envio pendente antes de consultar outro pneu.");setPneu(null);setMontagem(null);await lerPneu(empresa.trim(),fogo.trim());});}
 function editar(k,v){setForm(f=>({...f,[k]:v}));}
 async function salvar(e){
  e.preventDefault();
  await executar(async()=>{
   const params=montarMovimento(pneu,form),assinatura=JSON.stringify(params);
   if(pedido.current&&pedido.current.assinatura!==assinatura)throw Error("O envio anterior ainda precisa ser confirmado. Repita os mesmos dados ou confira o histórico.");
   if(!pedido.current)pedido.current={id:crypto.randomUUID(),assinatura};
   const {data,error}=await supabase.rpc("registrar_movimento_confirmado",{p_id:pedido.current.id,...params});
   if(error){
    // Erros SQL definitivos permitem corrigir; falhas de transporte conservam o identificador.
    if(/^[0-9A-Z]{5}$/.test(error.code??"")&&!["57014","08000","08006"].includes(error.code))pedido.current=null;
    throw error;
   }
   if(data!==pedido.current.id)throw Error("Operação sem confirmação. Confira o histórico.");
   pedido.current=null;setMensagem("Operação registrada no histórico.");
   await lerPneu(params.p_empresa,params.p_fogo);
  });
 }
 const nomeCarro=id=>carros.find(c=>c.id===id)?.numero_carro??id;
 return <div className="fleet-dashboard">
 <div className="fleet-toolbar"><div><h1>Movimentações e montagens confirmadas</h1><p>Instalação, retirada, confirmação e sulcos.</p></div><Link className="fleet-secondary" to="/movimentacoes/historico">Histórico legado</Link></div>
 <p className="fleet-warning">Nenhum vínculo antigo foi inferido. Uma posição sem montagem registrada não é garantia de vaga física. Confirme pessoalmente a identidade do pneu, o veículo, a posição e a operação realizada antes de gravar.</p>
 {(erro||erroBase)&&<p role="alert" className="fleet-error">{erro||erroBase}</p>}{mensagem&&<p role="status" className="fleet-panel">{mensagem}</p>}
 <section className="fleet-panel"><h2>Localizar pneu</h2><form className="fleet-form" onSubmit={buscar}><label>Empresa<input required disabled={ocupado} value={empresa} onChange={e=>setEmpresa(e.target.value)}/></label><label>Número de fogo<input required disabled={ocupado} value={fogo} onChange={e=>setFogo(e.target.value)}/></label><button className="fleet-action" disabled={ocupado}>Consultar</button></form></section>
 {pneu&&<section className="fleet-panel"><h2>{nomePneu(pneu)}</h2><p>{pneu.marca??"—"} · {pneu.medida??"—"} · Posição cadastrada: {pneu.posicao??"Não informada"} · Garagem: {pneu.garagem??"Não informada"} · Sulco: {pneu.sulco_atual??"—"}</p><p>{montagem?"Montagem confirmada: veículo "+nomeCarro(montagem.carro_id)+" / "+montagem.posicao:"Sem montagem confirmada"}</p>
 {operador&&<form className="fleet-form" onSubmit={salvar}>
 <label>Operação<select value={form.tipo} disabled={ocupado} onChange={e=>editar("tipo",e.target.value)}>{Object.entries(tipos).filter(([k])=>montagem?["retirada","sulco"].includes(k):["confirmacao","instalacao"].includes(k)).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></label>
 <label>Veículo<select required value={form.carro} disabled={ocupado||Boolean(montagem)} onChange={e=>editar("carro",e.target.value)}><option value="">Selecione</option>{carros.filter(c=>c.status==="ATIVO"||c.id===montagem?.carro_id).map(c=><option key={c.id} value={c.id}>{c.numero_carro} · {c.garagem_nome??"—"}</option>)}</select></label>
 <label>Posição<select required disabled={ocupado||Boolean(montagem)} value={form.posicao} onChange={e=>editar("posicao",e.target.value)}><option value="">Selecione</option>{posicoes.map(p=><option key={p}>{p}</option>)}</select></label>
 {form.tipo==="retirada"&&<label>Garagem de destino<select required disabled={ocupado} value={form.garagem} onChange={e=>editar("garagem",e.target.value)}><option value="">Selecione</option>{garagens.map(g=><option key={g.id} value={g.id}>{g.nome}</option>)}</select></label>}
 {form.tipo==="sulco"&&<label>Sulco (mm)<input required type="number" min="0" step="0.001" disabled={ocupado} value={form.mm} onChange={e=>editar("mm",e.target.value)}/></label>}
 <label className="fleet-form-full">Observação da verificação física<textarea required maxLength={500} disabled={ocupado} value={form.observacao} onChange={e=>editar("observacao",e.target.value)}/></label>
 <label className="fleet-form-full"><input type="checkbox" required disabled={ocupado} checked={form.confirmado} onChange={e=>editar("confirmado",e.target.checked)}/> Confirmo que verifiquei fisicamente o pneu, veículo e posição e que a operação informada corresponde à realidade.</label>
 <button className="fleet-action" disabled={ocupado||!form.confirmado}>Registrar operação</button></form>}
 </section>}
 <section className="fleet-panel"><div className="fleet-toolbar"><h2>Histórico rastreável</h2><button className="fleet-secondary" disabled={ocupado} onClick={()=>{setFiltro("");setPagina(0);setVersao(v=>v+1);}}>Todos os pneus</button></div>
 {eventos?.chave!==chave?<p role="status">Carregando…</p>:eventos.erro?<p role="alert" className="fleet-error">{eventos.erro}</p>:<div className="fleet-scroll"><table className="fleet-table"><thead><tr>{["Data","Pneu","Operação","Veículo","Posição","Observação"].map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{eventos.dados.map(r=><tr key={r.id}><td>{new Date(r.ocorrido_em).toLocaleString("pt-BR")}</td><td>{r.empresa} / {r.fogo}</td><td>{tipos[r.tipo]}</td><td>{nomeCarro(r.carro_id)}</td><td>{r.posicao}</td><td>{r.observacao}</td></tr>)}{!eventos.dados.length&&<tr><td colSpan={6}>Nenhuma operação confirmada.</td></tr>}</tbody></table></div>}
 <div className="fleet-toolbar"><button className="fleet-secondary" disabled={!pagina||ocupado} onClick={()=>setPagina(p=>p-1)}>Anterior</button><span>Página {pagina+1}</span><button className="fleet-secondary" disabled={ocupado||eventos?.chave!==chave||(pagina+1)*20>=(eventos?.total??0)} onClick={()=>setPagina(p=>p+1)}>Próxima</button></div></section>
 </div>;
}
