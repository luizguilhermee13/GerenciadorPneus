import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";

const campos = { posicao: "Posição", localizacao: "Localização", vida: "Vida", status_pneu: "Situação" };
const tamanho = 15;
const vazio = { local: "", garagem: "", medida: "" };

function mensagem(error) {
  if (["42501", "PGRST301"].includes(error?.code)) return "Seu perfil não tem permissão para esta operação.";
  if (["42P01", "PGRST205", "PGRST202"].includes(error?.code)) return "O módulo de conferência precisa da migração de estoque.";
  if (/fetch|network/i.test(error?.message ?? "")) return "Falha de conexão com o Supabase.";
  return error?.message || "Não foi possível concluir a operação.";
}

function exportar(conferencia) {
  const delimitar = (value) => {
    let texto = String(value ?? "");
    if (/^[\s]*[=+\-@]/.test(texto) && typeof value !== "number") texto = "'" + texto;
    return '"' + texto.replaceAll('"', '""') + '"';
  };
  const dados = [
    ["Data", "Garagem", "Localização", "Medida", "Categoria", "Sistema", "Físico", "Diferença", "Justificativa", "Observação"],
    ...conferencia.linhas.map(l => [
      conferencia.criado_em, conferencia.garagem, conferencia.localizacao, conferencia.medida,
      l.categoria, l.sistema, l.fisico, l.fisico - l.sistema, l.justificativa, conferencia.observacao,
    ]),
  ];
  const url = URL.createObjectURL(new Blob(["\ufeff", dados.map(l => l.map(delimitar).join(";")).join("\r\n")], { type: "text/csv;charset=utf-8" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = "conferencia-" + conferencia.id + ".csv";
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function Regras({ tipo, registros, atualizar }) {
  const categoria = tipo === "categorias";
  const [regra, setRegra] = useState({ nome: "", campo: categoria ? "vida" : "posicao", valor: "", prioridade: 100 });
  const [erro, setErro] = useState("");
  const [ocupado, setOcupado] = useState(false);

  async function salvar(event) {
    event.preventDefault();
    setErro("");
    setOcupado(true);
    const registro = { ...regra, nome: regra.nome.trim(), valor: regra.valor.trim() };
    if (!categoria) delete registro.prioridade;
    try {
      const { error } = await supabase.from("estoque_" + tipo).upsert(registro);
      if (error) throw error;
      atualizar();
    } catch (error) {
      setErro(mensagem(error));
    } finally {
      setOcupado(false);
    }
  }

  return <details className="fleet-panel">
    <summary>{categoria ? "Configurar categorias" : "Configurar localizações"}</summary>
    <ul className="stock-rules">{registros.map(item => <li key={item.nome}>
      <button className="fleet-text-link" onClick={() => setRegra(item)}>{item.nome}</button>
      {" · "}{campos[item.campo]}: {item.valor}{categoria && " · prioridade " + item.prioridade}
    </li>)}</ul>
    <form className="fleet-form" onSubmit={salvar}>
      <label>Nome<input required value={regra.nome} onChange={e => setRegra({ ...regra, nome: e.target.value })} /></label>
      <label>Campo<select value={regra.campo} onChange={e => setRegra({ ...regra, campo: e.target.value })}>
        {(categoria ? Object.keys(campos) : ["posicao", "localizacao"]).map(c => <option key={c} value={c}>{campos[c]}</option>)}
      </select></label>
      <label>{categoria ? "Valores no cadastro (separe por |)" : "Valor no cadastro"}<input required value={regra.valor} onChange={e => setRegra({ ...regra, valor: e.target.value })} /></label>
      {categoria && <label>Prioridade<input type="number" required value={regra.prioridade} onChange={e => setRegra({ ...regra, prioridade: Number(e.target.value) })} /></label>}
      <button className="fleet-secondary" disabled={ocupado}>Salvar configuração</button>
      {erro && <p className="fleet-error fleet-form-full" role="alert">{erro}</p>}
    </form>
  </details>;
}

export default function Conferencias({ operador }) {
  const [locais, setLocais] = useState([]);
  const [categorias, setCategorias] = useState([]);
  const [versao, setVersao] = useState(0);
  const [escopo, setEscopo] = useState(vazio);
  const [previa, setPrevia] = useState(null);
  const [observacao, setObservacao] = useState("");
  const [erro, setErro] = useState("");
  const [erroConfig, setErroConfig] = useState("");
  const [ativo, setAtivo] = useState(false);
  const [confirmacao, setConfirmacao] = useState("");
  const [periodo, setPeriodo] = useState({ inicio: "", fim: "" });
  const [pagina, setPagina] = useState(0);
  const [historico, setHistorico] = useState({ dados: [], total: 0, carregando: true });
  const [detalhe, setDetalhe] = useState(null);

  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      supabase.from("estoque_localizacoes").select("*").order("nome").abortSignal(controller.signal),
      supabase.from("estoque_categorias").select("*").order("prioridade").order("nome").abortSignal(controller.signal),
    ]).then(([loc, cat]) => {
      if (controller.signal.aborted) return;
      if (loc.error || cat.error) setErroConfig(mensagem(loc.error || cat.error));
      else { setLocais(loc.data); setCategorias(cat.data); setErroConfig(""); }
    });
    return () => controller.abort();
  }, [versao]);

  useEffect(() => {
    const controller = new AbortController();
    let consulta = supabase.from("estoque_conferencias").select("*", { count: "exact" })
      .order("criado_em", { ascending: false }).order("id");
    if (periodo.inicio) consulta = consulta.gte("criado_em", periodo.inicio + "T00:00:00-03:00");
    if (periodo.fim) consulta = consulta.lte("criado_em", periodo.fim + "T23:59:59.999999-03:00");
    consulta.range(pagina * tamanho, (pagina + 1) * tamanho - 1).abortSignal(controller.signal)
      .then(({ data, error, count }) => {
        if (!controller.signal.aborted) setHistorico({ dados: data ?? [], total: count ?? 0, erro: error && mensagem(error) });
      });
    return () => controller.abort();
  }, [pagina, periodo, versao]);

  function atualizar() {
    setPrevia(null);
    setHistorico(h => ({ ...h, carregando: true }));
    setVersao(v => v + 1);
  }

  function parametros() {
    return { p_local: escopo.local, p_garagem: escopo.garagem.trim(), p_medida: escopo.medida.trim() };
  }

  async function consultar(event) {
    event.preventDefault();
    setAtivo(true);
    setErro("");
    setConfirmacao("");
    setPrevia(null);
    try {
      const { data, error } = await supabase.rpc("estimar_estoque", parametros());
      if (error) throw error;
      if (!data?.length) throw new Error("Nenhuma localização correspondente.");
      setPrevia({ id: crypto.randomUUID(), linhas: data.map(l => ({ ...l, fisico: "", justificativa: "" })) });
    } catch (error) {
      setErro(mensagem(error));
    } finally {
      setAtivo(false);
    }
  }

  async function salvar(event) {
    event.preventDefault();
    setAtivo(true);
    setErro("");
    try {
      const { error } = await supabase.rpc("registrar_conferencia_estoque", {
        ...parametros(),
        p_id: previa.id,
        p_observacao: observacao,
        p_linhas: previa.linhas.map(l => ({ ...l, fisico: Number(l.fisico), justificativa: Number(l.fisico) === l.sistema ? "" : l.justificativa.trim() })),
      });
      if (error) throw error;
      setConfirmacao("Conferência gravada no histórico.");
      setObservacao("");
      setPagina(0);
      atualizar();
    } catch (error) {
      setErro(mensagem(error));
    } finally {
      setAtivo(false);
    }
  }

  return <div className="fleet-dashboard">
    <header className="fleet-toolbar">
      <div><h1>Estoque e inventário</h1><p>Conferência física por garagem, medida e categoria</p></div>
      <div className="stock-actions"><Link className="fleet-secondary" to="/estoque/resumo">Resumo do estoque</Link><Link className="fleet-secondary" to="/estoque/localizacoes">Consultar localização dos pneus</Link>
        <Link className="fleet-secondary" to="/pneus/inventario">Auditoria por veículo</Link></div>
    </header>
    {erroConfig && <p className="fleet-error" role="alert">{erroConfig}</p>}
    {confirmacao && <p role="status" className="fleet-panel">{confirmacao}</p>}
    <section className="fleet-panel">
      <h2>Saldo para conferência</h2>
      <form className="fleet-form" onSubmit={consultar}>
        <label>Localização<select required disabled={ativo} value={escopo.local} onChange={e => {
          setEscopo({ ...escopo, local: e.target.value }); setPrevia(null);
        }}><option value="">Selecione</option>{locais.map(l => <option key={l.nome}>{l.nome}</option>)}</select></label>
        {["garagem", "medida"].map(c => <label key={c}>{c === "garagem" ? "Garagem" : "Medida"}
          <input required disabled={ativo} value={escopo[c]} onChange={e => {
            setEscopo({ ...escopo, [c]: e.target.value }); setPrevia(null);
          }} /></label>)}
        <button className="fleet-action" disabled={ativo || !locais.length}>Consultar saldo</button>
      </form>
      {erro && <p role="alert" className="fleet-error">{erro}</p>}
      {previa && <form onSubmit={salvar}>
        <div className="fleet-scroll stock-offset"><table className="fleet-table">
          <thead><tr><th>Categoria</th><th>Sistema</th>{operador && <><th>Contagem física</th><th>Diferença</th><th>Justificativa</th></>}</tr></thead>
          <tbody>{previa.linhas.map((l, i) => <tr key={l.categoria}>
            <td>{l.categoria}</td><td>{l.sistema}</td>
            {operador && <><td><input type="number" required min="0" max="2147483647" step="1"
              aria-label={"Quantidade física: " + l.categoria} disabled={ativo} value={l.fisico}
              onChange={e => setPrevia({ ...previa, linhas: previa.linhas.map((item, n) =>
                n === i ? { ...item, fisico: e.target.value } : item) })} /></td>
              <td>{l.fisico === "" ? "—" : Number(l.fisico) - l.sistema}</td>
              <td><input maxLength={500} disabled={ativo || l.fisico === "" || Number(l.fisico) === l.sistema}
                aria-label={"Justificativa: " + l.categoria} value={l.justificativa}
                onChange={e => setPrevia({ ...previa, linhas: previa.linhas.map((item, n) =>
                  n === i ? { ...item, justificativa: e.target.value } : item) })} /></td></>}
          </tr>)}</tbody>
        </table></div>
        {operador && <div className="fleet-form stock-offset">
          <label>Observação<input maxLength={1000} value={observacao} onChange={e => setObservacao(e.target.value)} /></label>
          <button className="fleet-action" disabled={ativo}>Gravar conferência</button>
        </div>}
      </form>}
    </section>
    <section className="fleet-panel">
      <h2>Histórico de conferências</h2>
      <div className="fleet-filters">{["inicio", "fim"].map(c => <label key={c}>{c === "inicio" ? "De" : "Até"}
        <input type="date" value={periodo[c]} onChange={e => {
          setPeriodo({ ...periodo, [c]: e.target.value }); setPagina(0); setDetalhe(null);
          setHistorico(h => ({ ...h, carregando: true }));
        }} /></label>)}</div>
      {historico.erro ? <p className="fleet-error" role="alert">{historico.erro}</p>
        : historico.carregando ? <p role="status">Carregando histórico…</p>
        : !historico.dados.length ? <p className="fleet-muted">Nenhuma conferência no período.</p>
        : <div className="fleet-scroll stock-offset"><table className="fleet-table">
          <thead><tr><th>Data</th><th>Localização</th><th>Garagem</th><th>Medida</th><th>Relatório</th></tr></thead>
          <tbody>{historico.dados.map(c => <tr key={c.id}>
            <td>{new Date(c.criado_em).toLocaleString("pt-BR", { timeZone: "America/Sao_Paulo" })}</td><td>{c.localizacao}</td><td>{c.garagem}</td><td>{c.medida}</td>
            <td><button className="fleet-text-link" onClick={() => setDetalhe(c)}>Ver</button>{" · "}
              <button className="fleet-text-link" onClick={() => exportar(c)}>CSV</button></td>
          </tr>)}</tbody>
        </table></div>}
      <div className="stock-actions stock-offset">
        <button className="fleet-secondary" disabled={historico.carregando || !pagina} onClick={() => setPagina(p => p - 1)}>Anterior</button>
        <button className="fleet-secondary" disabled={historico.carregando || (pagina + 1) * tamanho >= historico.total} onClick={() => setPagina(p => p + 1)}>Próxima</button>
      </div>
      {detalhe && <div className="stock-offset">
        <h3>{detalhe.localizacao} · {detalhe.garagem} · {detalhe.medida}</h3>
        <ul>{detalhe.linhas.map(l => <li key={l.categoria}>{l.categoria}: sistema {l.sistema}, físico {l.fisico}, diferença {l.fisico - l.sistema}{l.justificativa && " · " + l.justificativa}</li>)}</ul>
        {detalhe.observacao && <p>{detalhe.observacao}</p>}
      </div>}
    </section>
    {operador && !erroConfig && <>
      <Regras tipo="localizacoes" registros={locais} atualizar={atualizar} />
      <Regras tipo="categorias" registros={categorias} atualizar={atualizar} />
    </>}
  </div>;
}
