import { useEffect, useMemo, useState } from "react";
import { Link } from "react-router-dom";
import { RefreshCw } from "lucide-react";
import { BarChart, Bar, XAxis, YAxis, Tooltip, CartesianGrid, ResponsiveContainer, LabelList } from "recharts";
import { supabase } from "../../services/supabaseClient";

const posicoes = new Set(["DD", "DE", "TDE", "TDI", "TEE", "TEI"]);
const texto = v => String(v ?? "").trim();
const normalizar = v => texto(v).toUpperCase();
const formatar = v => Number(v).toLocaleString("pt-BR");
const emPosicao = p => posicoes.has(normalizar(p.posicao));
const emEstoque = p => normalizar(p.posicao) === "ESTOQUE";
function sulcoValido(p) {
  if (!texto(p.sulco_atual)) return false;
  const n = Number(p.sulco_atual);
  return Number.isFinite(n) && n >= 0;
}
function agrupar(lista, obter, numerico = false) {
  const mapa = new Map();
  for (const p of lista) {
    const chave = obter(p);
    mapa.set(chave, (mapa.get(chave) || 0) + 1);
  }
  return [...mapa].map(([nome, quantidade]) => ({ nome, quantidade }))
    .sort((a,b) => numerico ? Number(a.nome) - Number(b.nome) : b.quantidade - a.quantidade);
}
async function buscarPneus() {
  const dados = [];
  const limite = 500;
  let inicio = 0;
  // Paginação evita o limite padrão de registros do Supabase.
  while (true) {
    const { data, error, count } = await supabase.from("pneus").select("uid,marca,vida,medida,sulco_atual,posicao,garagem,status_pneu", { count: "exact" }).order("uid").range(inicio, inicio + limite - 1);
    if (error) throw error;
    const lote = data || [];
    dados.push(...lote);
    inicio += lote.length;
    if (count !== null && inicio >= count) break;
    if (!lote.length) {
      if (count !== null && inicio < count) throw new Error("Consulta retornou menos registros do que o esperado.");
      break;
    }
    if (count === null && lote.length < limite) break;
  }
  return dados;
}
function Grafico({ titulo, dados, cor = "#009999" }) {
  return <section className="fleet-panel">
    <h2>{titulo}</h2>
    {dados.length ? <div className="fleet-plot"><ResponsiveContainer width="100%" height="100%">
      <BarChart data={dados} margin={{top:20,right:10,left:-15,bottom:12}}>
        <CartesianGrid strokeDasharray="3 3" vertical={false} />
        <XAxis dataKey="nome" tick={{fontSize:11}} interval={0} />
        <YAxis allowDecimals={false} tick={{fontSize:11}} />
        <Tooltip formatter={v => [formatar(v), "Quantidade"]} />
        <Bar dataKey="quantidade" fill={cor} radius={[4,4,0,0]}><LabelList dataKey="quantidade" position="top" fontSize={11} /></Bar>
      </BarChart>
    </ResponsiveContainer></div> : <p className="fleet-muted">Nenhum registro para os filtros selecionados.</p>}
  </section>;
}
export default function TelaInicial({ modo = "dashboard" }) {
  const [pneus, setPneus] = useState([]);
  const [carregando, setCarregando] = useState(true);
  const [erro, setErro] = useState("");
  const [revisao, setRevisao] = useState(0);
  const [filtros, setFiltros] = useState({ marca:"", medida:"", vida:"", garagem:"" });
  useEffect(() => {
    let ativo = true;
    buscarPneus().then(dados => { if (ativo) { setPneus(dados); setErro(""); } })
      .catch(e => { if (ativo) setErro(e.message || "Não foi possível consultar os pneus."); })
      .finally(() => { if (ativo) setCarregando(false); });
    return () => { ativo = false; };
  }, [revisao]);
  const filtrados = useMemo(() => pneus.filter(p => Object.entries(filtros).every(([campo, valor]) => !valor || texto(p[campo]) === valor)), [pneus, filtros]);
  const instalados = filtrados.filter(emPosicao);
  const medidos = instalados.filter(sulcoValido);
  const estoque = filtrados.filter(emEstoque);
  const semPosicao = filtrados.length - instalados.length - estoque.length;
  const sulcos = agrupar(medidos, p => Number(p.sulco_atual), true);
  const base = modo === "estoque" ? estoque : modo === "sulcos" ? medidos : filtrados;
  const marcas = agrupar(base, p => texto(p.marca) || "Não informada");
  const vidas = agrupar(base, p => texto(p.vida) || "Não informada");
  const titulo = modo === "sulcos" ? "Controle de sulcos" : modo === "estoque" ? "Estoque digital" : "Visão geral da frota";
  const tabela = modo === "sulcos" ? sulcos : marcas;
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar">
      <div><h1>{titulo}</h1><p>Indicadores dos registros cadastrados no sistema</p></div>
      <button className="fleet-action" disabled={carregando} onClick={() => { setCarregando(true); setErro(""); setRevisao(v => v + 1); }}><RefreshCw size={16} />{carregando ? "Atualizando..." : "Atualizar"}</button>
    </div>
    {erro ? <div role="alert" className="fleet-error">Falha na consulta: {erro}. Verifique a conexão e as permissões do Supabase.</div> :
    carregando ? <p role="status" className="fleet-panel">Carregando dados do Supabase...</p> : <>
      <div className="fleet-panel fleet-filters">
        {Object.entries({marca:"Marca", medida:"Medida", vida:"Vida", garagem:"Garagem"}).map(([campo,label]) => <label key={campo}>{label}
          <select value={filtros[campo]} onChange={e => setFiltros(v => ({...v,[campo]:e.target.value}))}>
            <option value="">Todas</option>
            {[...new Set(pneus.map(p => texto(p[campo])).filter(Boolean))].sort((a,b) => a.localeCompare(b,"pt-BR",{numeric:true})).map(v => <option key={v}>{v}</option>)}
          </select>
        </label>)}
        <button className="fleet-action" onClick={() => setFiltros({marca:"",medida:"",vida:"",garagem:""})}>Limpar filtros</button>
      </div>
      <div className="fleet-kpis">
        {[
          ["Total de registros",filtrados.length],
          ["Posições de veículo informadas",instalados.length],
          ["Posições com sulco",medidos.length],
          ["Posição ESTOQUE",estoque.length],
          ["Outras / sem posição",semPosicao]
        ].map(([label,v]) => <div className="fleet-kpi" key={label}><span>{label}</span><strong>{formatar(v)}</strong></div>)}
      </div>
      <p className="fleet-warning">O gráfico de sulcos conta cada registro nas posições DD, DE, TDE, TDI, TEE e TEI com sulco válido. Dois pneus do mesmo carro contam duas vezes. A base ainda não permite confirmar o vínculo de todos os pneus com seus carros; registros sem posição não entram no gráfico. Estoque considera apenas a posição ESTOQUE.</p>
      {modo !== "estoque" && <Grafico titulo="Quantidade de pneus por sulco nas posições dos veículos" dados={sulcos} />}
      <div className="fleet-charts"><Grafico titulo="Pneus por marca (10 maiores)" dados={marcas.slice(0,10)} /><Grafico titulo="Pneus por vida" dados={vidas} cor="#2563eb" /></div>
      <section className="fleet-panel">
        <h2>{modo === "sulcos" ? "Distribuição detalhada por sulco" : "Distribuição por marca"}</h2>
        <div className="fleet-scroll"><table className="fleet-table"><thead><tr><th>{modo === "sulcos" ? "Sulco (mm)" : "Marca"}</th><th>Quantidade</th></tr></thead><tbody>{tabela.map(r => <tr key={r.nome}><td>{r.nome}</td><td>{formatar(r.quantidade)}</td></tr>)}{!tabela.length && <tr><td colSpan={2}>Nenhum registro</td></tr>}</tbody></table></div>
      </section>
      <div className="fleet-toolbar"><Link className="fleet-action" to={modo==="estoque"?"/estoque/registros":"/pneus/busca"}>{modo==="estoque"?"Consultar registros do estoque":"Consultar pneus"}</Link><Link className="fleet-action" to="/estoque/conferencias">Conferência de estoque</Link><Link className="fleet-action" to="/movimentacoes">Montagens e medições</Link><Link className="fleet-action" to="/reformadora">Acessar recapadora</Link></div>
    </>}
  </div>;
}
