import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient"; // Importando o cliente do Supabase
import {
  Truck,
  RefreshCw,
  ClipboardList,
  History,
  BarChart3,
  Settings2,
} from "lucide-react";

function ReformadoraHome() {
  const [erro, setErro] = useState("");
  const [resumo, setResumo] = useState({ naRef: 0, entregues: 0 });
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    buscarDadosReais();
  }, []);

  const buscarDadosReais = async () => {
    try {
      setLoading(true);

      // 1. Buscar pneus que estão "Em Aberto" (Aguardando reforma ou em processo)
      // Contamos todos que NÃO foram entregues ainda
      const { count: naRef, error: errorAberto } = await supabase
        .from("itens_coleta")
        .select("*", { count: "exact", head: true })
        .neq("status_item", "ENTREGUE");

      // 2. Buscar pneus "Finalizados" (Histórico de entregas)
      const { count: entregues, error: errorEntregues } = await supabase
        .from("itens_coleta")
        .select("*", { count: "exact", head: true })
        .eq("status_item", "ENTREGUE");

      if (errorAberto || errorEntregues)
        throw new Error("Erro ao buscar contadores");

      setResumo({
        naRef: naRef || 0,
        entregues: entregues || 0,
      });
    } catch (err) {
      setErro(err.message);
    } finally {
      setLoading(false);
    }
  };

  const menus = [
    {
      label: "Enviar Coleta",
      sub: "Registrar saída de pneus",
      path: "/reformadora/enviar",
      icone: <Truck size={21} />,
    },
    {
      label: "Atualizar Coleta",
      sub: "Dar baixas e status",
      path: "/reformadora/atualizar",
      icone: <RefreshCw size={21} />,
    },
    {
      label: "Coletas Realizadas",
      sub: "Consultar registros",
      path: "/reformadora/consultar",
      icone: <ClipboardList size={21} />,
    },
    {
      label: "Histórico Geral",
      sub: "Linha do tempo de pneus",
      path: "/reformadora/historico",
      icone: <History size={21} />,
    },
    {
      label: "Indicadores e BI",
      sub: "Balanço e Estatísticas",
      path: "/reformadora/indicadores",
      icone: <BarChart3 size={21} />,
    },
    {
      label: "Dados Importantes",
      sub: "Configurações técnicas",
      path: "/reformadora/dados-importantes",
      icone: <Settings2 size={21} />,
    },
  ];

  return <main className="frota-dashboard">
    <div className="frota-titulo"><h1>Controle de recapagem</h1></div>
    <div className="frota-atalhos">{menus.map(item => <Link key={item.path} to={item.path}>
      <span className="frota-icone">{item.icone}</span><span>{item.label}<small>{item.sub}</small></span>
    </Link>)}</div>
    <section className="frota-card"><h2>Resumo das coletas</h2>
      {erro ? <p role="alert">{erro}</p> : loading ? <p>Carregando…</p> :
        <div className="frota-metricas">{[["Na reformadora",resumo.naRef],["Entregues",resumo.entregues]].map(([label,valor]) =>
          <div key={label}><small>{label}</small><br/><strong>{Number(valor).toLocaleString("pt-BR")}</strong></div>)}</div>}
    </section></main>;
}
export default ReformadoraHome;
