import { useEffect, useRef } from "react";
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
  return <main className="operacoes">
    <nav>{Object.entries(modulos).map(([rota, modulo]) =>
      <Link key={rota} aria-current={tipo === rota ? "page" : undefined} to={(demo ? "/demo/" : "/") + rota}>{modulo.titulo}</Link>
    )}</nav>
    {demo ? <p>Demonstração local • Empresa 27 • Fogo 00123 • Carro 1001. Os dados ficam neste navegador.</p>
      : <p>Frota no Supabase • <Link className="underline" to={"/demo/" + tipo}>Experimentar com dados de exemplo</Link></p>}
    <Painel key={tipo} tipo={tipo} demo={demo} />
  </main>;
}
