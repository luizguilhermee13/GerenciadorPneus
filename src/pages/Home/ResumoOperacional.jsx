import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";

const numero = new Intl.NumberFormat("pt-BR");

async function calibragem() {
  const { data, error } = await supabase.rpc("resumo_calibragem_frota");
  if (error) throw error;
  return {
    total: data.total,
    grupos: [
      { nome: "Até 15 dias", total: data.ate15 },
      { nome: "16 a 30 dias", total: data.ate30 },
      { nome: "Mais de 30 dias", total: data.acima30 },
      { nome: "Sem registro válido", total: data.sem_registro },
    ],
  };
}

async function leituras(signal) {
  const [coletas, conferencias, montagens, financeiro] = await Promise.all([
    supabase.from("itens_coleta").select("id", { count: "exact", head: true })
      .eq("status_item", "NA REFORMADORA").abortSignal(signal),
    supabase.from("estoque_conferencias").select("id,criado_em,garagem,localizacao,medida,linhas,observacao")
      .order("criado_em", { ascending: false }).order("id").limit(5).abortSignal(signal),
    supabase.rpc("resumo_pneus_montados"),
    supabase.rpc("resumo_financeiro_pneus"),
  ]);
  return { coletas, conferencias, montagens, financeiro };
}

function falha(error) {
  if (["42501", "PGRST301"].includes(error?.code)) return "Seu perfil não tem permissão para consultar estes dados.";
  if (["42P01", "PGRST202", "PGRST205"].includes(error?.code)) return "Disponível após a migração correspondente em homologação.";
  if (/fetch|network/i.test(error?.message ?? "")) return "Falha de conexão com o Supabase.";
  return "Não foi possível consultar estes dados.";
}

export default function ResumoOperacional({ revisao }) {
  const [dados, setDados] = useState(null);
  useEffect(() => {
    const controller = new AbortController();
    Promise.allSettled([calibragem(), leituras(controller.signal)]).then(([cal, leit]) => {
      if (!controller.signal.aborted) setDados({ cal, leit });
    });
    return () => controller.abort();
  }, [revisao]);

  if (!dados) return <p role="status" className="fleet-panel">Carregando calibragem, coletas e conferências…</p>;
  const { cal, leit } = dados;
  const { coletas, conferencias, montagens, financeiro } = leit.value ?? { coletas: { error: leit.reason }, conferencias: { error: leit.reason }, montagens: { error: leit.reason }, financeiro: { error: leit.reason } };
  return <>
    <div className="fleet-charts">
      <section className="fleet-panel">
        <div className="fleet-toolbar"><h2>Calibragem dos veículos com status ATIVO</h2><Link className="fleet-text-link" to="/calibragem">Histórico</Link></div>
        {cal.status === "rejected" ? <p className="fleet-error">{falha(cal.reason)}</p>
          : !cal.value.total ? <p className="fleet-muted">Nenhum veículo com status ATIVO.</p>
          : <ul className="fleet-distribution">{cal.value.grupos.map(g => {
            const pct = g.total / cal.value.total;
            return <li key={g.nome}><div><span>{g.nome}</span><strong>{numero.format(g.total)} · {pct.toLocaleString("pt-BR", { style: "percent", maximumFractionDigits: 1 })}</strong></div>
              <meter min={0} max={1} value={pct} aria-label={g.nome} /></li>;
          })}</ul>}
        <p className="fleet-muted">O cadastro ainda não comprova quais veículos estão operantes.</p>
      </section>
      <section className="fleet-panel">
        <div className="fleet-toolbar"><h2>Na reformadora</h2><Link className="fleet-text-link" to="/reformadora">Abrir reformadora</Link></div>
        {coletas.error ? <p className="fleet-error">{falha(coletas.error)}</p>
          : <><strong className="fleet-operational-total">{numero.format(coletas.count)}</strong><p className="fleet-muted">Itens de coleta com status NA REFORMADORA</p></>}
      </section>
    </div>
    <section className="fleet-panel">
      <div className="fleet-toolbar"><h2>Montagens confirmadas e CORE</h2><Link className="fleet-text-link" to="/carros">Abrir frota</Link></div>
      {montagens.error ? <p className="fleet-muted">Resumo de montagens indisponível.</p>
        : <p>{montagens.data.montados} montados · {montagens.data.core} CORE em uso · {montagens.data.sem_classificacao} sem identificação CORE</p>}
    </section>
    <section className="fleet-panel">
      <div className="fleet-toolbar"><h2>Custos de pneus</h2><Link className="fleet-text-link" to="/custos">Abrir financeiro</Link></div>
      {financeiro.error ? <p className="fleet-muted">Resumo financeiro indisponível.</p>
        : <p>Notas emitidas no mês: {Number(financeiro.data.mes).toLocaleString("pt-BR", { style: "currency", currency: "BRL" })}
          {" · "}Parcelas em aberto: {Number(financeiro.data.aberto).toLocaleString("pt-BR", { style: "currency", currency: "BRL" })}</p>}
    </section>
    <section className="fleet-panel">
      <div className="fleet-toolbar"><h2>Últimas conferências de estoque</h2><Link className="fleet-text-link" to="/estoque">Ver histórico</Link></div>
      {conferencias.error ? <p className="fleet-error">{falha(conferencias.error)}</p>
        : !conferencias.data.length ? <p className="fleet-muted">Nenhuma conferência registrada.</p>
        : <div className="fleet-scroll"><table className="fleet-table">
          <thead><tr><th>Data</th><th>Garagem e localização</th><th>Medida</th><th>Faltas</th><th>Sobras</th><th>Observação</th></tr></thead>
          <tbody>{conferencias.data.map(c => {
            const faltas = c.linhas.reduce((total, l) => total + Math.max(0, l.sistema - l.fisico), 0);
            const sobras = c.linhas.reduce((total, l) => total + Math.max(0, l.fisico - l.sistema), 0);
            return <tr key={c.id}><td>{new Date(c.criado_em).toLocaleDateString("pt-BR", { timeZone: "America/Sao_Paulo" })}</td>
              <td>{c.garagem} · {c.localizacao}</td><td>{c.medida}</td><td>{faltas}</td><td>{sobras}</td><td>{c.observacao || "—"}</td></tr>;
          })}</tbody>
        </table></div>}
    </section>
  </>;
}
