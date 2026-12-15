import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { consultar, mensagemOperacao, montarDados, posicoes, registrarOperacao, tipos } from "../../services/operacaoPneus";

const paginaTamanho = 20;
const carroCampos = "id,numero_carro,garagem_nome,status,tipo,uso,ano";
const pneuCampos = 'uid,"Emp","Nr Pneu",marca,medida,desenho,vida,sulco_atual,km_rodada,posicao,localizacao,garagem,status_pneu';
const dataHora = new Intl.DateTimeFormat("pt-BR", { dateStyle: "short", timeStyle: "short", timeZone: "America/Sao_Paulo" });

function valorEvento(e) {
  const d = e.dados;
  switch (e.tipo) {
    case "retirada": return [d.destino, d.garagem].filter(Boolean).join(" · ");
    case "instalacao": return [d.posicao_anterior, d.localizacao_anterior].filter(Boolean).join(" · ") || "Origem sem cadastro";
    case "calibragem": return d.antes + " → " + d.depois + " PSI";
    case "sulco": return d.mm + " mm" + (d.km == null ? "" : " · " + d.km + " km");
    case "core": return d.core ? "CORE" : "Não CORE";
    default: return "—";
  }
}

function Historico({ carro, uid, tipo, versao }) {
  const [pagina, setPagina] = useState(0);
  const [estado, setEstado] = useState(null);
  const chave = [carro, uid, tipo, versao, pagina].join(":");
  useEffect(() => {
    const controller = new AbortController();
    let q = supabase.from("pneu_eventos").select("*", { count: "exact" })
      .order("ocorrido_em", { ascending: false }).order("id").range(pagina * paginaTamanho, (pagina + 1) * paginaTamanho - 1);
    if (carro) q = q.eq("carro_id", carro);
    if (uid) q = q.eq("pneu_uid", uid);
    if (tipo === "movimentacoes") q = q.in("tipo", ["instalacao", "retirada"]);
    else if (tipo) q = q.eq("tipo", tipo);
    consultar(q.abortSignal(controller.signal))
      .then(({ data, count }) => { if (!controller.signal.aborted) setEstado({ chave, data, count }); })
      .catch(error => { if (!controller.signal.aborted) setEstado({ chave, erro: mensagemOperacao(error) }); });
    return () => controller.abort();
  }, [carro, uid, tipo, pagina, versao, chave]);

  return <section className="fleet-panel">
    <h2>Histórico rastreável</h2>
    {estado?.chave !== chave ? <p role="status">Carregando histórico…</p> : estado.erro
      ? <p role="alert" className="fleet-error">{estado.erro}</p>
      : !estado.data.length ? <p className="fleet-muted">Nenhum evento registrado neste recorte.</p>
      : <div className="fleet-scroll"><table className="fleet-table">
        <thead><tr><th>Data</th><th>Operação</th><th>Pneu</th><th>Veículo / posição</th><th>Detalhe</th><th>Observação</th><th>Responsável</th></tr></thead>
        <tbody>{estado.data.map(e => <tr key={e.id}>
          <td>{dataHora.format(new Date(e.ocorrido_em))}</td><td>{tipos[e.tipo]}</td>
          <td><Link className="fleet-text-link" to={"/pneus/rastreio/" + encodeURIComponent(e.pneu_uid)}>{e.empresa} / {e.fogo}</Link></td>
          <td>{e.carro_id ? <Link className="fleet-text-link" to={"/carros/" + e.carro_id}>{e.posicao || "Veículo"}</Link> : "—"}</td>
          <td>{valorEvento(e)}</td><td>{e.observacao || "—"}</td><td>{e.responsavel}</td>
        </tr>)}</tbody>
      </table></div>}
    <div className="stock-actions stock-offset">
      <button className="fleet-secondary" disabled={!pagina || estado?.chave !== chave} onClick={() => setPagina(pagina - 1)}>Anterior</button>
      <button className="fleet-secondary" disabled={estado?.chave !== chave || (pagina + 1) * paginaTamanho >= (estado?.count ?? 0)} onClick={() => setPagina(pagina + 1)}>Próxima</button>
    </div>
  </section>;
}

function Formulario({ tipo, carro, pneu, montagens, locais, concluir }) {
  const [processando, setProcessando] = useState(false);
  const [erro, setErro] = useState("");
  const montagem = ["retirada", "sulco", "calibragem"].includes(tipo);
  async function salvar(event) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const posicao = form.get("posicao");
    const atual = montagens.find(m => m.posicao === posicao);
    const alvo = montagem ? atual?.pneu : pneu;
    if (montagem && !alvo) return;
    setErro("");
    setProcessando(true);
    try {
      await registrarOperacao({
        p_empresa: alvo?.Emp ?? form.get("empresa").trim(), p_fogo: alvo?.["Nr Pneu"] ?? form.get("fogo").trim(),
        p_tipo: tipo, p_carro: carro ?? null, p_posicao: posicao,
        p_dados: montarDados(tipo, form), p_observacao: form.get("observacao"),
      });
      concluir(tipos[tipo] + " registrada.");
    } catch (error) {
      setErro(mensagemOperacao(error));
    } finally {
      setProcessando(false);
    }
  }

  return <form className="fleet-form" onSubmit={salvar}>
    {tipo === "instalacao" && <>
      <label>Empresa<input name="empresa" required /></label>
      <label>Número de fogo<input name="fogo" required /></label>
    </>}
    {tipo !== "core" && <label>Posição<select name="posicao" required defaultValue="">
      <option value="">Selecione</option>
      {(montagem ? montagens.filter(m => m.pneu).map(m => m.posicao)
        : posicoes.filter(pos => !montagens.some(m => m.posicao === pos))).map(pos => <option key={pos}>{pos}</option>)}
    </select></label>}
    {tipo === "retirada" && <>
      <label>Destino<select name="destino" required defaultValue=""><option value="">Selecione</option>
        {locais.map(l => <option key={l.nome}>{l.nome}</option>)}</select></label>
      <label>Garagem de destino<input name="garagem" required /></label>
    </>}
    {tipo === "sulco" && <>
      <label>Sulco (mm)<input name="mm" type="number" min="0" step="any" required /></label>
      <label>Quilometragem do pneu<input name="km" type="number" min="0" step="any" /></label>
    </>}
    {tipo === "calibragem" && <>
      <label>Pressão anterior (PSI)<input name="antes" type="number" min="0" step="any" required /></label>
      <label>Pressão atual (PSI)<input name="depois" type="number" min="0.01" step="any" required /></label>
    </>}
    {tipo === "core" && <label>Identificação CORE<select name="core" required defaultValue="">
      <option value="">Selecione</option><option value="sim">CORE</option><option value="nao">Não CORE</option>
    </select></label>}
    <label>Observação<input name="observacao" maxLength={500} /></label>
    <div><button className="fleet-action" disabled={processando}>{processando ? "Gravando…" : "Registrar"}</button></div>
    {erro && <p className="fleet-error fleet-form-full" role="alert">{erro}</p>}
  </form>;
}

async function detalhe({ carro, uid, signal }) {
  if (carro) {
    const [veiculo, montagens, locais, ultimaCalibragem] = await Promise.all([
      consultar(supabase.from("carros").select(carroCampos).eq("id", carro).limit(1).abortSignal(signal)),
      consultar(supabase.from("pneu_montagens").select("*").eq("carro_id", carro).abortSignal(signal)),
      consultar(supabase.from("estoque_localizacoes").select("nome").order("nome").abortSignal(signal)),
      consultar(supabase.from("pneu_eventos").select("ocorrido_em").eq("carro_id", carro)
        .eq("tipo", "calibragem").order("ocorrido_em", { ascending: false }).limit(1).abortSignal(signal)),
    ]);
    const uids = montagens.data.map(m => m.pneu_uid);
    const pneus = uids.length ? (await consultar(supabase.from("pneus").select(pneuCampos).in("uid", uids).abortSignal(signal))).data : [];
    const classes = uids.length ? (await consultar(supabase.from("pneu_classificacoes").select("*").in("pneu_uid", uids).abortSignal(signal))).data : [];
    return { entidade: veiculo.data[0], ultimaCalibragem: ultimaCalibragem.data[0]?.ocorrido_em, locais: locais.data, montagens: montagens.data.map(m => ({
      ...m, pneu: pneus.find(p => p.uid === m.pneu_uid), core: classes.find(c => c.pneu_uid === m.pneu_uid)?.core,
    })) };
  }
  const [pneu, montagens, classificacao] = await Promise.all([
    consultar(supabase.from("pneus").select(pneuCampos).eq("uid", uid).limit(1).abortSignal(signal)),
    consultar(supabase.from("pneu_montagens").select("*").eq("pneu_uid", uid).abortSignal(signal)),
    consultar(supabase.from("pneu_classificacoes").select("core").eq("pneu_uid", uid).abortSignal(signal)),
  ]);
  return { entidade: pneu.data[0], montagens: montagens.data, core: classificacao.data[0]?.core };
}

function RastreioComplementar({ uid }) {
  const [dados, setDados] = useState(null);
  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      consultar(supabase.from("itens_coleta").select("id,status_item,data_entrega,motivo_saida,coletas(numero_nota,data_envio)")
        .eq("pneu_uid", uid).order("id").limit(20).abortSignal(controller.signal)),
      consultar(supabase.from("pneu_sucatas").select("estado,baixado_em,dados").eq("pneu_uid", uid).limit(1).abortSignal(controller.signal)),
    ]).then(([coletas, sucatas]) => {
      if (!controller.signal.aborted) setDados({ coletas: coletas.data, sucata: sucatas.data[0] });
    }).catch(error => {
      if (!controller.signal.aborted) setDados({ erro: mensagemOperacao(error) });
    });
    return () => controller.abort();
  }, [uid]);
  return <section className="fleet-panel">
    <h2>Reformadora e sucateamento</h2>
    {!dados ? <p role="status">Carregando vínculos…</p> : dados.erro
      ? <p className="fleet-error" role="alert">{dados.erro}</p> : <>
        {!dados.coletas.length ? <p className="fleet-muted">Nenhum item de coleta com vínculo confirmado.</p> : <>
          <p className="fleet-muted">Até 20 itens de coleta vinculados.</p>
          <ul>{dados.coletas.map(c => <li key={c.id}>
            {c.coletas?.numero_nota ?? "Sem nota"} · {c.status_item} · {c.motivo_saida || "Sem serviço"}
            {c.data_entrega ? " · Retorno: " + c.data_entrega : ""}
          </li>)}</ul>
        </>}
        {dados.sucata && <p>Sucateamento: {{ analise: "aguardando análise", baixa_pendente: "aguardando baixa", baixado: "baixado" }[dados.sucata.estado]}
          {dados.sucata.dados.motivo ? " · " + dados.sucata.dados.motivo : ""}</p>}
      </>}
  </section>;
}

const labelCore = valor => valor === undefined ? "CORE não informado" : valor ? "CORE" : "Não CORE";

export function DetalheOperacional({ operador }) {
  const { carro, uid } = useParams();
  return <Detalhe key={carro ?? uid} carro={carro} uid={uid} operador={operador} />;
}

function Detalhe({ carro, uid, operador }) {
  const [valor, setValor] = useState(null);
  const [versao, setVersao] = useState(0);
  const [tipo, setTipo] = useState(carro ? "instalacao" : "core");
  const [feedback, setFeedback] = useState("");
  useEffect(() => {
    const controller = new AbortController();
    detalhe({ carro, uid, signal: controller.signal })
      .then(dados => { if (!controller.signal.aborted) setValor(dados); })
      .catch(error => { if (!controller.signal.aborted) setValor({ erro: mensagemOperacao(error) }); });
    return () => controller.abort();
  }, [carro, uid, versao]);

  if (!valor) return <p className="fleet-panel" role="status">Carregando detalhes…</p>;
  if (valor.erro) return <p className="fleet-error" role="alert">{valor.erro}</p>;
  const { entidade, montagens } = valor;
  if (!entidade) return <p className="fleet-panel">Nenhum registro encontrado.</p>;
  return <div className="fleet-dashboard">
    <header className="fleet-toolbar"><div>
      <h1>{carro ? "Veículo " + entidade.numero_carro : "Pneu " + entidade.Emp + " / " + entidade["Nr Pneu"]}</h1>
      <p>{carro ? [entidade.garagem_nome, entidade.status, entidade.tipo, entidade.ano].filter(Boolean).join(" · ")
        : [entidade.marca, entidade.medida, entidade.vida, entidade.status_pneu, labelCore(valor.core)].filter(Boolean).join(" · ")}</p>
    </div><Link className="fleet-secondary" to={carro ? "/carros" : "/pneus/busca"}>Voltar</Link></header>
    {feedback && <p className="fleet-panel" role="status">{feedback}</p>}
    <section className="fleet-panel">
      <h2>{carro ? "Posições confirmadas" : "Localização atual"}</h2>
      {carro && <p className="fleet-muted">Última calibragem registrada por posição: {valor.ultimaCalibragem ? dataHora.format(new Date(valor.ultimaCalibragem)) : "Sem registro"}.</p>}
      {carro ? <div className="fleet-scroll"><table className="fleet-table">
        <thead><tr><th>Posição</th><th>Pneu</th><th>Sulco</th><th>Identificação</th></tr></thead>
        <tbody>{posicoes.map(pos => {
          const m = montagens.find(item => item.posicao === pos);
          return <tr key={pos}><td>{pos}</td>
            <td>{m?.pneu ? <Link className="fleet-text-link" to={"/pneus/rastreio/" + encodeURIComponent(m.pneu.uid)}>{m.pneu.Emp} / {m.pneu["Nr Pneu"]}</Link> : "Sem montagem registrada"}</td>
            <td>{m?.pneu?.sulco_atual != null ? m.pneu.sulco_atual + " mm" : "—"}</td><td>{m ? labelCore(m.core) : "—"}</td></tr>;
        })}</tbody>
      </table></div> : montagens.length
        ? <Link className="fleet-text-link" to={"/carros/" + montagens[0].carro_id}>Veículo vinculado · {montagens[0].posicao}</Link>
        : <p>{[entidade.garagem, entidade.localizacao, entidade.posicao].filter(Boolean).join(" · ") || "Sem localização cadastrada"} · Sem montagem confirmada</p>}
    </section>
    {operador && <section className="fleet-panel">
      <h2>Registrar operação</h2>
      {carro && <div className="stock-actions stock-offset">{["instalacao","retirada","sulco","calibragem"].map(item =>
        <button key={item} className="fleet-secondary" aria-pressed={tipo === item} onClick={() => setTipo(item)}>{tipos[item]}</button>)}</div>}
      <div className="stock-offset">
        <Formulario key={tipo + versao} tipo={tipo} carro={carro} pneu={uid ? entidade : null} montagens={montagens}
          locais={valor.locais ?? []} concluir={texto => { setFeedback(texto); setValor(null); setVersao(v => v + 1); }} />
      </div>
    </section>}
    {uid && <RastreioComplementar uid={uid} />}
    <Historico carro={carro} uid={uid} versao={versao} />
  </div>;
}

function DistribuicaoSulcos() {
  const [estado, setEstado] = useState(null);
  useEffect(() => {
    let ativo = true;
    consultar(supabase.rpc("resumo_pneus_montados"))
      .then(({ data }) => { if (ativo) setEstado({ data }); })
      .catch(error => { if (ativo) setEstado({ erro: mensagemOperacao(error) }); });
    return () => { ativo = false; };
  }, []);
  return <section className="fleet-panel">
    <h2>Sulcos atuais das montagens confirmadas</h2>
    {!estado ? <p role="status">Carregando distribuição…</p> : estado.erro
      ? <p role="alert" className="fleet-error">{estado.erro}</p>
      : !estado.data.sulcos.length ? <p className="fleet-muted">Sem sulcos registrados em montagens confirmadas.</p>
      : <ul className="fleet-distribution">{estado.data.sulcos.map(g => <li key={g.mm}>
        <div><span>{g.mm} mm</span><strong>{g.quantidade} pneu(s)</strong></div>
        <meter min={0} max={estado.data.montados} value={g.quantidade} aria-label={g.mm + " mm"} />
      </li>)}</ul>}
  </section>;
}

export function HistoricoPneus({ tipo }) {
  const nomes = { movimentacoes: "Movimentações rastreáveis", calibragem: "Calibragem por posição", sulco: "Medições de sulco" };
  return <div className="fleet-dashboard">
    <header className="fleet-toolbar"><div><h1>{nomes[tipo]}</h1><p>Para registrar uma operação, selecione o veículo e a posição.</p></div>
      <div className="stock-actions"><Link className="fleet-action" to="/carros">Abrir frota</Link>
        {!import.meta.env.VITE_ESTOQUE_PREVIEW && <Link className="fleet-secondary"
          to={tipo === "sulco" ? "/sulcos/resumo" : "/" + tipo + "/historico"}>{tipo === "sulco" ? "Resumo do cadastro" : "Histórico anterior"}</Link>}
      </div></header>
    {tipo === "sulco" && <DistribuicaoSulcos />}
    <Historico tipo={tipo} />
  </div>;
}
