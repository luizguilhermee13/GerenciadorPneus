import React, { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";

export default function PneusHome() {

  const [resumo, setResumo] = useState({
    total: 0,
    reformadora: 0,
    estoque: 0,
  });
  const [loading, setLoading] = useState(true);

  const [erro, setErro] = useState("");
  useEffect(() => {
    async function carregarDados() {
      try {
        setLoading(true);
        const { data, error } = await supabase
          .from("contagem_pneus_view")
          .select("*");
        if (error) throw error;
        if (!data?.length) throw new Error("Resumo indisponível.");
        if (data && data.length > 0) {
          const info = data[0];
          setResumo({
            total: info.total || 0,
            reformadora: info.reforma || 0,
            estoque: info.estoque || 0,
          });
        }
      } catch (error) {
        setErro(error.message);
      } finally {
        setLoading(false);
      }
    }
    carregarDados();
  }, []);

  const cards = [
    {
      title: "Busca Geral",
      path: "/pneus/busca",
    },
    {
      title: "Inventário",
      path: "/pneus/inventario",
    }, // CARD ADICIONADO
    {
      title: "Cadastrar Novo",
      path: "/pneus/cadastro",
    },
    {
      title: "Consultar coletas",
      path: "/pneus/na-reforma",
    },
    {
      title: "Pneus a Remover",
      path: "/pneus/remover",
    },
  ];

  return <main className="frota-dashboard">
    <div className="frota-titulo"><h1>Gerenciamento de pneus</h1></div>
    <div className="frota-atalhos">{cards.map(card => <Link key={card.path} to={card.path}>{card.title}</Link>)}</div>
    <section className="frota-card"><h2>Resumo da frota</h2>
      {erro ? <p role="alert">{erro}</p> : loading ? <p>Carregando…</p> :
        <div className="frota-metricas">{[["Total",resumo.total],["Em reforma",resumo.reformadora],["Em estoque",resumo.estoque]].map(([label,valor]) =>
          <div key={label}><small>{label}</small><br/><strong>{Number(valor).toLocaleString("pt-BR")}</strong></div>)}</div>}
    </section></main>;
}
