import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import "./painel.css";

export default function AcessoOperador({ children }) {
  const [sessao, setSessao] = useState(undefined);
  const [cadastro, setCadastro] = useState(false);
  const [mensagem, setMensagem] = useState("");
  const [ocupado, setOcupado] = useState(false);

  useEffect(() => {
    const { data } = supabase.auth.onAuthStateChange((_evento, atual) => setSessao(atual));
    return () => data.subscription.unsubscribe();
  }, []);
  async function enviar(event) {
    event.preventDefault();
    const form = event.currentTarget;
    const dados = { email: form.email.value.trim(), password: form.senha.value };
    setOcupado(true);
    setMensagem("");
    try {
      const resposta = cadastro ? await supabase.auth.signUp({
        ...dados, options: { emailRedirectTo: window.location.origin }
      }) : await supabase.auth.signInWithPassword(dados);
      if (resposta.error) throw resposta.error;
      if (cadastro && !resposta.data.session) setMensagem("Confira seu e-mail para confirmar o cadastro. Depois, entre com sua senha.");
      form.reset();
    } catch (e) { setMensagem(e.message); }
    finally { setOcupado(false); }
  }
  if (sessao === undefined) return <p>Carregando acesso…</p>;
  if (sessao?.user?.email_confirmed_at && String(sessao.user.app_metadata?.frota_operador) === "true") {
    return <><div className="sem-impressao text-right px-4"><button onClick={() => supabase.auth.signOut()}>Sair</button></div>{children}</>;
  }
  return <main className="operacoes"><h1>Acesso à frota</h1>
    {sessao ? <><p>Esta conta precisa de confirmação de e-mail e autorização de operador. Após a liberação, entre novamente.</p>
      <button onClick={() => supabase.auth.signOut()}>Sair</button></> :
      <><form onSubmit={enviar}>
        <label>E-mail<input type="email" name="email" required autoComplete="username" /></label>
        <label>Senha<input type="password" name="senha" required autoComplete={cadastro ? "new-password" : "current-password"} /></label>
        <button disabled={ocupado}>{cadastro ? "Criar conta" : "Entrar"}</button>
      </form><button onClick={() => { setCadastro(!cadastro); setMensagem(""); }}>{cadastro ? "Já tenho conta" : "Primeiro acesso"}</button></>}
    <p role="status">{mensagem}</p><Link className="underline" to="/demo">Abrir demonstração</Link>
  </main>;
}
