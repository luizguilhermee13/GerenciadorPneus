import { useEffect, useMemo, useState } from "react";
import { chaveEscopo, consultarEscopo, escopoSelecionado, obterVinculos, podeConsultar } from "../../services/escopos.js";
import { criarClienteEscoposDemo, nomePerfil, perfisDemo } from "../../preview/escoposDemo.js";

const modulos = [
  ["pneus", "Pneus no escopo", "operacao.ler"],
  ["financeiro", "Resumo financeiro", "financeiro.ler"],
  ["usuarios", "Usuários e vínculos", "acessos.ler"],
  ["auditoria", "Auditoria", "auditoria.ler"],
];
const moeda = valor => Number(valor).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
function Tabela({ colunas, linhas }) {
  if (!linhas.length) return <p className="fleet-muted">Nenhum registro neste escopo.</p>;
  return <div className="fleet-scroll"><table className="fleet-table">
    <thead><tr>{colunas.map(c => <th key={c} scope="col">{c}</th>)}</tr></thead>
    <tbody>{linhas.map((l, i) => <tr key={i}>{l.map((v, j) => <td key={j}>{v ?? "—"}</td>)}</tr>)}</tbody>
  </table></div>;
}

function Dados({ cliente, chave, modulo }) {
  const [resultado, setResultado] = useState(null);
  useEffect(() => {
    let ativo = true;
    consultarEscopo(cliente, chave, modulo).then(
      data => { if (ativo) setResultado({ data }); },
      () => { if (ativo) setResultado({ erro: "Consulta indisponível ou acesso não autorizado." }); },
    );
    return () => { ativo = false; };
  }, [cliente, chave, modulo]);
  if (!resultado) return <p role="status">Carregando dados do escopo…</p>;
  if (resultado.erro) return <p role="alert" className="fleet-error">{resultado.erro}</p>;
  const data = resultado.data;
  if (modulo === "financeiro") return <div className="fleet-kpis">
    <div className="fleet-kpi"><span>Lançamentos do mês</span><strong>{moeda(data.mes)}</strong></div>
    <div className="fleet-kpi"><span>Parcelas em aberto</span><strong>{moeda(data.aberto)}</strong></div>
  </div>;
  if (modulo === "pneus") return <Tabela colunas={["Empresa", "Nº de fogo", "Vida", "Posição", "Sulco (mm)", "Situação"]}
    linhas={data.map(p => [p.empresa, p.fogo, p.vida, p.posicao, p.sulco, p.situacao])} />;
  if (modulo === "usuarios") return <Tabela colunas={["Usuário fictício", "Perfil", "Vínculo", "Habilitação"]}
    linhas={data.map(u => [u.usuario, nomePerfil(u.perfil), u.ativo ? "Ativo" : "Inativo", u.habilitado ? "Sim" : "Não"])} />;
  return <Tabela colunas={["Data", "Módulo", "Ação", "Responsável"]}
    linhas={data.map(e => [new Date(e.ocorrido_em).toLocaleString("pt-BR"), e.modulo, e.acao, e.responsavel ?? e.origem_responsavel])} />;
}
function Escopos({ perfil }) {
  const cliente = useMemo(() => criarClienteEscoposDemo(perfil), [perfil]);
  const [estado, setEstado] = useState(null);
  const [chave, setChave] = useState("");
  const [modulo, setModulo] = useState("");
  useEffect(() => {
    let ativo = true;
    obterVinculos(cliente).then(
      vinculos => { if (ativo) setEstado({ vinculos }); },
      () => { if (ativo) setEstado({ erro: true }); },
    );
    return () => { ativo = false; };
  }, [cliente]);
  if (!estado) return <p role="status">Carregando vínculos…</p>;
  if (estado.erro) return <p className="fleet-error" role="alert">Não foi possível carregar vínculos.</p>;
  const vinculo = escopoSelecionado(estado.vinculos, chave);
  const disponiveis = modulos.filter(([, , acao]) => podeConsultar(vinculo, acao));
  const selecionado = disponiveis.find(([id]) => id === modulo)?.[0] ?? disponiveis[0]?.[0];
  return <>
    <section className="fleet-panel fleet-filters">
      <label>Empresa e garagem
        <select value={chave} onChange={e => { setChave(e.target.value); setModulo(""); }}>
          <option value="">Selecione o escopo</option>
          {estado.vinculos.map(v => <option key={chaveEscopo(v)} value={chaveEscopo(v)}>Empresa {v.empresa} · Garagem {v.garagem_id}</option>)}
        </select>
      </label>
      <p className="fleet-muted">Perfil no escopo: <strong>{nomePerfil(vinculo?.perfil)}</strong></p>
    </section>
    {!estado.vinculos.length && <p className="fleet-warning">Nenhum vínculo disponível.</p>}
    {!vinculo && estado.vinculos.length > 0 && <p className="fleet-panel">Selecione uma empresa e garagem para consultar os dados.</p>}
    {vinculo && <section className="fleet-panel">
      <div className="stock-actions">
        {disponiveis.map(([id, titulo]) => <button type="button" key={id}
          className={id === selecionado ? "fleet-action" : "fleet-secondary"}
          aria-pressed={id === selecionado} onClick={() => setModulo(id)}>{titulo}</button>)}
      </div>
      <div className="stock-offset">
        {selecionado ? <Dados key={JSON.stringify([chave, selecionado])} cliente={cliente} chave={chave} modulo={selecionado} />
          : <p>Nenhuma consulta disponível para este perfil.</p>}
      </div>
    </section>}
  </>;
}
export default function Etapa6Preview() {
  const [perfil, setPerfil] = useState("consulta");
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar"><div><h1>Gestão de acessos e escopos</h1><p>Etapa 6 · Demonstração isolada</p></div></div>
    <p className="fleet-warning">Dados fictícios, somente consulta. A troca de identidade abaixo não altera a sessão real nem concede acesso às telas antigas. Não há conexão ao Supabase nesta área.</p>
    <section className="fleet-panel fleet-filters">
      <label>Identidade de teste
        <select value={perfil} onChange={e => setPerfil(e.target.value)}>
          {perfisDemo.map(p => <option key={p} value={p}>{nomePerfil(p)}</option>)}
        </select>
      </label>
    </section>
    <Escopos key={perfil} perfil={perfil} />
  </div>;
}
