import { useEffect, useMemo, useState } from "react";
import { chaveEscopo, consultarEscopo, escopoSelecionado, obterVinculos, podeConsultar } from "../../services/escopos.js";
import { criarAmbienteEscoposDemo, nomePerfil, identidadesDemo, nomeIdentidade, usuarioDemo } from "../../preview/escoposDemo.js";
import { consultarSucatasDemo } from "../../services/sucatasEscopo.js";
import { consultarCorrecoesDemo } from "../../services/correcoesEscopo.js";
import { consultarAjustesDemo } from "../../services/ajustesEscopo.js";
import { consultarEstornosDemo } from "../../services/estornosEscopo.js";
const nomeUsuario=id=>nomeIdentidade(identidadesDemo.find(i=>usuarioDemo(i)===id)??"");
const nomeUsuarioAdmin=id=>{const i=identidadesDemo.find(p=>usuarioDemo(p)===id);return i?nomeIdentidade(i)+" demo":id.endsWith("000006")?"Conta habilitada sem perfil":id.endsWith("000007")?"Operador legado":id;};
import GestaoVinculos from "./GestaoVinculos.jsx";
import SucatasEscopo from "./SucatasEscopo.jsx";
import CorrecoesEscopo from "./CorrecoesEscopo.jsx";
import AjustesEscopo from "./AjustesEscopo.jsx";
import EstornosEscopo from "./EstornosEscopo.jsx";

const modulos = [
  ["pneus", "Pneus no escopo", "operacao.ler"],
  ["sucatas", "Aprovações de sucateamento", "operacao.ler"],
  ["correcoes", "Correções de medições", "operacao.ler"],
  ["ajustes", "Ajustes de estoque", "estoque.solicitar_ajuste"],
  ["financeiro", "Resumo financeiro", "financeiro.ler"],
  ["estornos", "Estornos financeiros", "financeiro.ler"],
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

function Dados({ cliente, chave, modulo, identidade }) {
  const [resultado, setResultado] = useState(null);
  const [versao, setVersao] = useState(0);
  const [mensagem, setMensagem] = useState("");
  useEffect(() => {
    let ativo = true;
    consultarEscopo(cliente, chave, modulo).then(
      data => { if (ativo) setResultado({ data }); },
      () => { if (ativo) setResultado({ erro: "Consulta indisponível ou acesso não autorizado." }); },
    );
    return () => { ativo = false; };
  }, [cliente, chave, modulo, versao]);
  if (!resultado) return <p role="status">Carregando dados do escopo…</p>;
  if (resultado.erro) return <p role="alert" className="fleet-error">{resultado.erro}</p>;
  const data = resultado.data;
  if (modulo === "financeiro") return <div className="fleet-kpis">
    <div className="fleet-kpi"><span>Lançamentos do mês</span><strong>{moeda(data.mes)}</strong></div>
    <div className="fleet-kpi"><span>Parcelas em aberto</span><strong>{moeda(data.aberto)}</strong></div>
  </div>;
  if (modulo === "pneus") return <Tabela colunas={["Empresa", "Nº de fogo", "Vida", "Posição", "Localização", "Sulco (mm)", "Situação"]}
    linhas={data.map(p => [p.empresa, p.fogo, p.vida, p.posicao, p.localizacao, p.sulco, p.situacao])} />;
  if (modulo === "usuarios") return <>
    {mensagem && <p role="status" className="fleet-muted">{mensagem}</p>}
    <GestaoVinculos cliente={cliente} chave={chave} usuario={usuarioDemo(identidade)} nomeUsuario={nomeUsuarioAdmin} nomePerfil={nomePerfil} data={data} atualizar={salvo => {
      setMensagem(salvo === true ? "Alteração registrada na demonstração." : "");
      setResultado(null);
      setVersao(v => v + 1);
    }} />
  </>;
  return <Tabela colunas={["Data", "Módulo", "Ação", "Responsável"]}
    linhas={data.map(e => [new Date(e.ocorrido_em).toLocaleString("pt-BR"), e.modulo, e.acao, e.responsavel ?? e.origem_responsavel])} />;
}
function Escopos({ perfil, ambiente }) {
  const cliente = useMemo(() => ambiente.criarCliente(perfil), [ambiente, perfil]);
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
  const disponiveis = modulos.filter(([id, , acao]) => podeConsultar(vinculo, acao) || (id === "ajustes" && podeConsultar(vinculo, "estoque.aprovar_ajuste")));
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
        {selecionado === "estornos" ? <EstornosEscopo key={chave} cliente={cliente} chave={chave} usuario={usuarioDemo(perfil)} consultar={consultarEstornosDemo} nomeUsuario={nomeUsuario} /> : selecionado === "ajustes" ? <AjustesEscopo key={chave} cliente={cliente} chave={chave} usuario={usuarioDemo(perfil)} consultar={consultarAjustesDemo} /> : selecionado === "correcoes" ? <CorrecoesEscopo key={chave} cliente={cliente} chave={chave} usuario={usuarioDemo(perfil)} consultar={consultarCorrecoesDemo} /> : selecionado === "sucatas" ? <SucatasEscopo key={chave} cliente={cliente} chave={chave} usuario={usuarioDemo(perfil)} consultar={consultarSucatasDemo} /> : selecionado ? <Dados key={JSON.stringify([chave, selecionado])} cliente={cliente} chave={chave} modulo={selecionado} identidade={perfil} />
          : <p>Nenhuma consulta disponível para este perfil.</p>}
      </div>
    </section>}
  </>;
}
export default function Etapa6Preview() {
  const [perfil, setPerfil] = useState("consulta");
  const [ambiente] = useState(criarAmbienteEscoposDemo);
  return <div className="fleet-dashboard fleet-etapa6">
    <div className="fleet-toolbar"><div><h1>Gestão de acessos e escopos</h1><p>Etapa 6 · Demonstração isolada</p></div></div>
    <p className="fleet-warning">Dados fictícios. Alterações de vínculos, fichas, medições, ajustes e pagamentos ficam apenas na memória desta área e são descartadas ao sair da tela ou recarregar. A troca de identidade não altera a sessão real nem concede acesso às telas antigas. Não há conexão ao Supabase.</p>
    <section className="fleet-panel fleet-filters">
      <label>Identidade de teste
        <select value={perfil} onChange={e => setPerfil(e.target.value)}>
          {identidadesDemo.map(p => <option key={p} value={p}>{nomeIdentidade(p)}</option>)}
        </select>
      </label>
    </section>
    <Escopos key={perfil} perfil={perfil} ambiente={ambiente} />
  </div>;
}
