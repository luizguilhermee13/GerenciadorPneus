import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { consultar, mensagemOperacao } from "../../services/operacaoPneus";

const estados = { analise: "Aguardando análise", baixa_pendente: "Aguardando baixa", baixado: "Baixados" };
const tamanho = 20;
const data = valor => valor ? new Date(valor).toLocaleString("pt-BR", { timeZone: "America/Sao_Paulo" }) : "—";

function formValues(event) {
  event.preventDefault();
  return Object.fromEntries([...new FormData(event.currentTarget)].map(([k, v]) => [k, v.trim()]));
}

const grupos = { vida: "Vida", marca: "Marca", medida: "Medida", motivo: "Motivo", regiao: "Região", mes: "Mês e ano", km: "Quilometragem" };

function IndicadoresSucatas({ versao }) {
  const [grupo, setGrupo] = useState("vida");
  const [resultado, setResultado] = useState(null);
  const chave = grupo + versao;
  useEffect(() => {
    let ativo = true;
    consultar(supabase.rpc("resumo_sucatas", { p_grupo: grupo }))
      .then(({ data }) => { if (ativo) setResultado({ chave, data }); })
      .catch(error => { if (ativo) setResultado({ chave, erro: mensagemOperacao(error) }); });
    return () => { ativo = false; };
  }, [grupo, chave]);
  return <section className="fleet-panel">
    <h2>Indicadores de baixas</h2>
    <div className="fleet-filters"><label>Agrupar por<select value={grupo} onChange={e => setGrupo(e.target.value)}>
      {Object.entries(grupos).map(([id, nome]) => <option key={id} value={id}>{nome}</option>)}
    </select></label></div>
    <p className="fleet-muted">Até 20 grupos com mais registros de baixa.</p>
    {resultado?.chave !== chave ? <p role="status">Carregando indicadores…</p> : resultado.erro
      ? <p className="fleet-error" role="alert">{resultado.erro}</p>
      : !resultado.data.length ? <p className="fleet-muted">Nenhuma baixa registrada.</p>
      : <ul className="fleet-distribution stock-offset">{resultado.data.map(r => <li key={r.grupo}>
        <div><span>{r.grupo}</span><strong>{r.quantidade}</strong></div>
        <meter min={0} max={resultado.data[0].quantidade} value={r.quantidade} aria-label={r.grupo} />
      </li>)}</ul>}
  </section>;
}

export default function Sucatas({ operador }) {
  const [estado, setEstado] = useState("analise");
  const [pagina, setPagina] = useState(0);
  const [versao, setVersao] = useState(0);
  const [dados, setDados] = useState(null);
  const [ficha, setFicha] = useState(null);
  const [erro, setErro] = useState("");
  const [feedback, setFeedback] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const chave = [estado, pagina, versao].join(":");

  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      consultar(supabase.from("pneu_sucatas").select("*", { count: "exact" }).eq("estado", estado)
        .order("criado_em", { ascending: false }).order("id").range(pagina * tamanho, (pagina + 1) * tamanho - 1).abortSignal(controller.signal)),
      consultar(supabase.from("pneu_motivos_sucata").select("*").order("codigo").abortSignal(controller.signal)),
    ]).then(([fichas, motivos]) => {
      if (!controller.signal.aborted) setDados({ chave, fichas, motivos: motivos.data });
    }).catch(e => {
      if (!controller.signal.aborted) setDados({ chave, erro: mensagemOperacao(e) });
    });
    return () => controller.abort();
  }, [estado, pagina, versao, chave]);

  async function executar(acao, mensagem, destino, onSuccess) {
    setOcupado(true);
    setErro("");
    setFeedback("");
    try {
      await acao();
      onSuccess?.();
      setFeedback(mensagem);
      setFicha(null);
      setEstado(destino);
      setPagina(0);
      setVersao(v => v + 1);
    } catch (e) {
      setErro(mensagemOperacao(e));
    } finally {
      setOcupado(false);
    }
  }

  function transitar(acao, valores) {
    const destino = acao === "aprovar" ? "baixa_pendente" : acao === "baixar" ? "baixado" : "analise";
    return executar(() => consultar(supabase.rpc("registrar_sucata_pneu", {
      p_empresa: valores.empresa, p_fogo: valores.fogo, p_acao: acao,
      p_motivo: valores.motivo ?? null, p_observacao: valores.observacao ?? null, p_foto: valores.foto ?? null,
    })), "Pneu registrado em " + estados[destino].toLowerCase() + ".", destino);
  }

  return <div className="fleet-dashboard">
    <header className="fleet-toolbar"><div><h1>Sucateamento</h1><p>Triagem, aprovação e baixa pelo identificador do pneu.</p></div></header>
    {erro && <p role="alert" className="fleet-error">{erro}</p>}
    {feedback && <p role="status" className="fleet-panel">{feedback}</p>}
    {operador && <details className="fleet-panel">
      <summary>Enviar pneu para análise</summary>
      <form className="fleet-form stock-offset" onSubmit={e => transitar("analise", formValues(e))}>
        <label>Empresa<input name="empresa" required /></label>
        <label>Número de fogo<input name="fogo" required /></label>
        <label>Foto (URL HTTPS)<input name="foto" type="url" pattern="https://.+" maxLength={1000} /></label>
        <label>Observação<input name="observacao" maxLength={500} /></label>
        <div><button className="fleet-action" disabled={ocupado}>Enviar para análise</button></div>
      </form>
    </details>}
    {operador && <details className="fleet-panel">
      <summary>Cadastrar ou atualizar motivo</summary>
      <form className="fleet-form stock-offset" onSubmit={e => {
        const form = e.currentTarget;
        const valores = formValues(e);
        executar(() => consultar(supabase.from("pneu_motivos_sucata").upsert(valores)),
          "Motivo salvo.", estado, () => form.reset());
      }}>
        <label>Código<input name="codigo" maxLength={30} required /></label>
        <label>Descrição<input name="descricao" maxLength={160} required /></label>
        <label>Região danificada<input name="regiao" maxLength={80} required /></label>
        <label>Motivo no sistema<input name="motivo_sistema" maxLength={120} /></label>
        <div><button className="fleet-action" disabled={ocupado}>Salvar motivo</button></div>
      </form>
    </details>}
    <section className="fleet-panel">
      <div className="stock-actions">
        {Object.entries(estados).map(([id, nome]) => <button key={id} className="fleet-secondary" aria-pressed={estado === id} onClick={() => {
          setEstado(id); setPagina(0); setFicha(null);
        }}>{nome}</button>)}
      </div>
      <h2 className="stock-offset">{estados[estado]}</h2>
      {dados?.chave !== chave ? <p role="status">Carregando fichas…</p> : dados.erro
        ? <p role="alert" className="fleet-error">{dados.erro}</p>
        : !dados.fichas.data.length ? <p className="fleet-muted">Nenhum pneu nesta fila.</p>
        : <div className="fleet-scroll"><table className="fleet-table">
          <thead><tr><th>Pneu</th><th>Marca / medida</th><th>Vida / DOT</th><th>KM</th><th>Motivo</th><th>Baixa</th><th>Ficha</th></tr></thead>
          <tbody>{dados.fichas.data.map(r => <tr key={r.id}>
            <td><Link className="fleet-text-link" to={"/pneus/rastreio/" + encodeURIComponent(r.pneu_uid)}>{r.empresa} / {r.fogo}</Link></td>
            <td>{r.dados.marca ?? "—"} / {r.dados.medida ?? "—"}</td><td>{r.dados.vida ?? "—"} / {r.dados.dot ?? "—"}</td>
            <td>{r.dados.km ?? "—"}</td><td>{r.dados.motivo ?? "—"}</td><td>{data(r.baixado_em)}</td>
            <td><button className="fleet-text-link" onClick={() => setFicha(r)}>Abrir ficha</button></td>
          </tr>)}</tbody>
        </table></div>}
      <div className="stock-actions stock-offset">
        <button className="fleet-secondary" disabled={!pagina} onClick={() => { setPagina(p => p - 1); setFicha(null); }}>Anterior</button>
        <button className="fleet-secondary" disabled={dados?.chave !== chave || (pagina + 1) * tamanho >= (dados?.fichas?.count ?? 0)}
          onClick={() => { setPagina(p => p + 1); setFicha(null); }}>Próxima</button>
      </div>
    </section>
    {ficha && <section className="fleet-panel">
      <h2>Ficha {ficha.empresa} / {ficha.fogo}</h2>
      <p>Reformas concluídas com vínculo confirmado: {ficha.dados.reformas_vinculadas ?? "—"}.</p>
      <p>{ficha.observacao || "Sem observações."}</p>
      <p>Abertura: {data(ficha.criado_em)} · Aprovação: {data(ficha.aprovado_em)} · Baixa: {data(ficha.baixado_em)}</p>
      {ficha.motivo_codigo && <p>{ficha.motivo_codigo} · {ficha.dados.motivo} · {ficha.dados.regiao} · {ficha.dados.motivo_sistema || "Sem código no sistema"}</p>}
      {ficha.foto_url && <a className="fleet-text-link" href={ficha.foto_url} target="_blank" rel="noreferrer">Abrir foto</a>}
      {operador && ficha.estado === "analise" && <form className="fleet-form stock-offset" onSubmit={e => transitar("aprovar", { ...ficha, ...formValues(e) })}>
        <label>Motivo<select name="motivo" required defaultValue="">
          <option value="">Selecione</option>
          {dados.motivos.map(m => <option key={m.codigo} value={m.codigo}>{m.codigo} · {m.descricao} ({m.regiao})</option>)}
        </select></label>
        <div><button className="fleet-action" disabled={ocupado}>Aprovar sucateamento</button></div>
      </form>}
      {operador && ficha.estado === "baixa_pendente" && <div className="stock-offset">
        <button className="fleet-action" disabled={ocupado} onClick={() => transitar("baixar", ficha)}>Confirmar baixa</button>
      </div>}
    </section>}
    <IndicadoresSucatas versao={versao} />
  </div>;
}
