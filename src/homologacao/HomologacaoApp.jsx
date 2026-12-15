import {useEffect,useMemo,useState} from "react";
import AmbienteEscopos from "../pages/Etapa6/AmbienteEscopos.jsx";
function Entrar({cliente}){
 const [erro,setErro]=useState(""),[ocupado,setOcupado]=useState(false);
 async function enviar(e){
  e.preventDefault();if(ocupado)return;
  const campos=new FormData(e.currentTarget);setErro("");setOcupado(true);
  try{
   const {error}=await cliente.auth.signInWithPassword({email:String(campos.get("email")).trim(),password:String(campos.get("senha"))});
   if(error)throw Error("Login não confirmado.");
  }catch{setErro("Não foi possível entrar na homologação. Verifique a conta de teste.");}
  finally{setOcupado(false);}
 }
 return <form className="fleet-panel fleet-form fleet-signin-form" onSubmit={enviar}>
  <h1 className="fleet-form-full">Entrar na homologação</h1>
  <p className="fleet-form-full">Utilize somente uma conta de teste autorizada. A sessão não é persistida no navegador.</p>
  {erro&&<p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
  <label className="fleet-form-full">E-mail<input name="email" type="email" autoComplete="username" required disabled={ocupado}/></label>
  <label className="fleet-form-full">Senha<input name="senha" type="password" autoComplete="current-password" required disabled={ocupado}/></label>
  <button className="fleet-action fleet-form-full" disabled={ocupado}>{ocupado?"Entrando…":"Entrar"}</button>
 </form>;
}
export default function HomologacaoApp({cliente,referencia}){
 const [sessao,setSessao]=useState(undefined),[verificada,setVerificada]=useState(null),[versao,setVersao]=useState(0),[saindo,setSaindo]=useState(false),[erroSaida,setErroSaida]=useState("");
 const rpc=useMemo(()=>Object.freeze({rpc:(nome,args)=>cliente.rpc(nome,args)}),[cliente]);
 useEffect(()=>{
  const {data:{subscription}}=cliente.auth.onAuthStateChange((_evento,s)=>{setSessao(s);});
  return()=>subscription.unsubscribe();
 },[cliente]);
 useEffect(()=>{
  if(!sessao)return;
  let ativo=true;
  cliente.auth.getUser(sessao.access_token).then(({data,error})=>{
   if(ativo)setVerificada({sessao,versao,usuario:!error&&data.user?.id===sessao.user?.id&&!data.user.is_anonymous?data.user.id:null});
  },()=>{if(ativo)setVerificada({sessao,versao,usuario:null});});
  return()=>{ativo=false;};
 },[cliente,sessao,versao]);
 async function sair(){
  setSaindo(true);setErroSaida("");
  try{
   const {error}=await cliente.auth.signOut({scope:"local"});
   if(error)throw Error("Saída não confirmada.");
   setSessao(null);setVerificada(null);
  }catch{setErroSaida("Saída não confirmada. Tente novamente ou feche esta página de homologação.");}
  finally{setSaindo(false);}
 }
 const atual=verificada?.sessao===sessao&&verificada?.versao===versao?verificada:null;
 return <main className="fleet-main">
 <header className="fleet-panel"><h2>Homologação isolada · Gerenciador de Pneus</h2><p className="fleet-warning">Projeto de teste: {referencia}. Não utilizar dados ou contas de produção.</p>
 {sessao&&<button className="fleet-secondary" disabled={saindo} onClick={sair}>Sair da homologação</button>}
 {erroSaida&&<p role="alert">{erroSaida}</p>}</header>
 {saindo||erroSaida?<p role="status">Acesso aos módulos suspenso.</p>:sessao===undefined?<p role="status">Verificando sessão…</p>:!sessao?<Entrar cliente={cliente}/>:!atual?<p role="status">Confirmando identidade…</p>:!atual.usuario?<><p role="alert">Identidade não confirmada. Nenhum módulo liberado.</p><button className="fleet-secondary" onClick={()=>setVersao(v=>v+1)}>Verificar novamente</button></>:<AmbienteEscopos cliente={rpc} usuario={atual.usuario}/>}
 </main>;
}
