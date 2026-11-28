import { useState } from "react";
import { supabase } from "../../services/supabaseClient";

export default function Login() {
  const [erro, setErro] = useState("");
  const [enviando, setEnviando] = useState(false);

  async function entrar(event) {
    event.preventDefault();
    const campos = new FormData(event.currentTarget);
    setErro("");
    setEnviando(true);
    try {
      const { error } = await supabase.auth.signInWithPassword({
        email: campos.get("email").trim(),
        password: campos.get("senha"),
      });
      if (error) setErro(error.status === 400
        ? "Não foi possível entrar com o e-mail e a senha informados."
        : "Não foi possível conectar ao serviço de autenticação. Tente novamente.");
    } catch {
      setErro("Não foi possível conectar ao serviço de autenticação. Tente novamente.");
    } finally {
      setEnviando(false);
    }
  }

  return (
    <main className="fleet-signin">
      <form className="fleet-panel fleet-form fleet-signin-form" onSubmit={entrar}>
        <h1 className="fleet-form-full">Entrar no Gerenciador de Pneus</h1>
        {erro && <p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
        <label className="fleet-form-full">E-mail
          <input name="email" type="email" autoComplete="username" required />
        </label>
        <label className="fleet-form-full">Senha
          <input name="senha" type="password" autoComplete="current-password" required />
        </label>
        <button className="fleet-action fleet-form-full" disabled={enviando}>
          {enviando ? "Entrando…" : "Entrar"}
        </button>
      </form>
    </main>
  );
}
