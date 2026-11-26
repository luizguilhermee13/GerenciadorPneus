import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { abrirPainel, demonstracao, modulos } from "./painel";
import "./painel.css";

const banco = {
  async listar(tipo, inicio, limite) {
    const { data, error } = await supabase.from("frota_registros").select("*")
      .eq("tipo", tipo).order("criado_em", { ascending: false }).order("id")
      .range(inicio, inicio + limite - 1);
    if (error) throw error;
    return data;
  },
  async salvar(registro) {
    const { error } = await supabase.from("frota_registros").insert(registro);
    if (!error) return;
    if (error.code === "23505") {
      const { data } = await supabase.from("frota_registros").select("id").eq("id", registro.id).maybeSingle();
      if (data) return;
    }
    throw error;
  }
};

function Painel({ tipo, demo }) {
  const root = useRef(null);
  useEffect(() => abrirPainel(root.current, tipo, demo ? demonstracao : banco), [tipo, demo]);
  return <div ref={root} />;
}

export default function Operacoes({ tipo, demo = false }) {
  const [usuario, setUsuario] = useState(null);
  const [erro, setErro] = useState("");
  useEffect(() => {
    if (demo) return;
    const { data } = supabase.auth.onAuthStateChange((_evento, sessao) => setUsuario(sessao?.user || null));
    return () => data.subscription.unsubscribe();
  }, [demo]);
  async function entrar(event) {
    event.preventDefault();
    const form = event.currentTarget;
    const { error } = await supabase.auth.signInWithPassword({
      email: form.email.value.trim(), password: form.senha.value
    });
    form.senha.value = "";
    setErro(error?.message || "");
  }
  return <main className="operacoes">
    <nav>{Object.entries(modulos).map(([rota, modulo]) =>
      <Link key={rota} aria-current={tipo === rota ? "page" : undefined} to={(demo ? "/demo/" : "/") + rota}>{modulo.titulo}</Link>
    )}</nav>
    {demo ? <p>Demonstração local • Empresa 27 • Fogo 00123 • Carro 1001. Os dados ficam neste navegador.</p>
      : <p>Frota no Supabase • <Link className="underline" to={"/demo/" + tipo}>Experimentar com dados de exemplo</Link></p>}
    {!demo && !usuario ? <><h1>{modulos[tipo].titulo}</h1><form onSubmit={entrar}>
      <label>E-mail do operador<input type="email" name="email" required autoComplete="username" /></label>
      <label>Senha<input type="password" name="senha" required autoComplete="current-password" /></label>
      <button>Entrar</button></form><p role="alert">{erro}</p></>
      : <>{!demo && <button onClick={async () => { const { error } = await supabase.auth.signOut(); setErro(error?.message || ""); }}>Sair</button>}
        {usuario && erro && <p role="alert">{erro}</p>}{!demo && String(usuario?.app_metadata?.frota_operador) !== "true" ? <p role="alert">Sua conta precisa da permissão de operador de frota.</p> : <Painel key={(demo ? "demo" : usuario?.id) + tipo} tipo={tipo} demo={demo} />}</>}
  </main>;
}
