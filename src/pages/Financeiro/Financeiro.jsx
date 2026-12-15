import { useEffect, useState } from "react";
import { supabase } from "../../services/supabaseClient";
import { aviso, brl, centavos, centavosItem, hoje, moeda, obter, todas } from "../../services/financeiroDados";

const grupos = { pneu: "Pneus novos", recapagem: "Recapagens", conserto: "Consertos", ferramenta: "Ferramentas", material: "Materiais", outros: "Outros serviços" };
const notaVazia = () => ({ numero:"", serie:"", emissao:hoje(), empresa:"", garagem:"", fornecedor_id:"", condicao:"", observacao:"", total:"", coleta_id:"" });
const itemNovo = () => ({ chave:crypto.randomUUID(), categoria_id:"", descricao:"", quantidade:"1", unitario:"", coleta_item_id:"" });
const parcelaNova = () => ({ chave:crypto.randomUUID(), vencimento:hoje(), valor:"" });

function Campo({ label, tipo = "text", value, change, required = true, step }) {
  return <label>{label}<input type={tipo} value={value} onChange={e => change(e.target.value)} required={required} step={step} /></label>;
}
function Selecao({ label, value, change, opcoes, required = false }) {
  return <label>{label}<select required={required} value={value} onChange={e => change(e.target.value)}>
    <option value="">{required ? "Selecione" : "Todos / sem vínculo"}</option>
    {opcoes.map(([id, nome]) => <option key={id} value={id}>{nome}</option>)}
  </select></label>;
}
const opcoes = dados => dados.map(x => [x.id, x.nome]);

function Cadastro({ fornecedores, sucesso }) {
  const [erro, setErro] = useState("");
  const [ocupado, setOcupado] = useState(false);
  async function salvar(e) {
    e.preventDefault();
    const form = e.currentTarget;
    const entrada = Object.fromEntries([...new FormData(form)].map(([k,v]) => [k,v.trim()]));
    if (fornecedores) entrada.documento ||= null;
    setOcupado(true); setErro("");
    try {
      await obter(supabase.from(fornecedores ? "fin_fornecedores" : "fin_categorias").insert(entrada));
      form.reset();
      sucesso();
    } catch (error) { setErro(aviso(error)); }
    finally { setOcupado(false); }
  }
  return <details className="fleet-panel"><summary>{fornecedores ? "Cadastrar fornecedor" : "Cadastrar categoria de serviço"}</summary>
    <form className="fleet-form stock-offset" onSubmit={salvar}>
      <label>Nome<input name="nome" required /></label>
      {fornecedores ? <label>Documento<input name="documento" /></label> :
        <label>Grupo<select name="grupo">{Object.entries(grupos).map(([id,n]) => <option key={id} value={id}>{n}</option>)}</select></label>}
      <div><button className="fleet-action" disabled={ocupado}>{fornecedores ? "Salvar fornecedor" : "Salvar categoria"}</button></div>
      {erro && <p className="fleet-error fleet-form-full" role="alert">{erro}</p>}
    </form>
  </details>;
}

function Lancamento({ fornecedores, categorias, sucesso }) {
  const [nota, setNota] = useState(notaVazia);
  const [itens, setItens] = useState(() => [itemNovo()]);
  const [parcelas, setParcelas] = useState(() => [parcelaNova()]);
  const [coleta, setColeta] = useState(null);
  const [erro, setErro] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const total = itens.reduce((s,i) => s + centavosItem(i.quantidade,i.unitario),0);
  const totalParcelas = parcelas.reduce((s,p) => s + centavos(p.valor),0);
  const editar = (campo, valor) => setNota(n => ({ ...n,[campo]:valor }));
  const editarLinha = (set, chave, campo, valor) => set(rows => rows.map(r => r.chave === chave ? {...r,[campo]:valor} : r));

  async function localizar() {
    setErro(""); setColeta(null);
    setItens(rows => rows.map(i => ({...i, coleta_item_id:""})));
    editar("coleta_id", "");
    if (!nota.coleta_id && !entradaColeta.trim()) return;
    try {
      const rows = await todas("coletas", "id,numero_nota,data_envio,id_reformadora", q => q.eq("numero_nota", entradaColeta.trim()));
      if (rows.length !== 1) throw Error("Informe uma nota de coleta que identifique exatamente uma coleta.");
      const dados = await todas("itens_coleta", "id,numero_fogo,pneu_uid,empresa_pneu,motivo_saida,data_entrega", q =>
        q.eq("id_coleta", rows[0].id).eq("status_item", "ENTREGUE"));
      setColeta({ ...rows[0], itens:dados.filter(i => i.pneu_uid) });
      editar("coleta_id", rows[0].id);
    } catch(e) { setErro(aviso(e)); }
  }
  const [entradaColeta, setEntradaColeta] = useState("");

  async function salvar(event) {
    event.preventDefault(); setErro(""); setOcupado(true);
    try {
      if (!Number.isSafeInteger(total) || !Number.isSafeInteger(totalParcelas) || centavos(nota.total) !== total || total !== totalParcelas || total <= 0) throw Error("Confira se o valor da nota é igual à soma de itens e parcelas.");
      await obter(supabase.rpc("registrar_nota_pneu", {
        p_nota: {...nota, id:crypto.randomUUID(), coleta_id:nota.coleta_id || null},
        p_itens: itens.map(i => ({
          categoria_id:i.categoria_id, descricao:i.descricao, quantidade:i.quantidade,
          unitario:i.unitario, coleta_item_id:i.coleta_item_id || null,
        })),
        p_parcelas: parcelas.map(({vencimento,valor},i) => ({ordem:i+1,vencimento,valor})),
      }));
      setNota(notaVazia()); setItens([itemNovo()]); setParcelas([parcelaNova()]);
      setColeta(null); setEntradaColeta(""); sucesso();
    } catch(e) { setErro(aviso(e)); }
    finally { setOcupado(false); }
  }

  return <details className="fleet-panel"><summary>Lançar nota fiscal</summary>
    <form onSubmit={salvar} className="stock-offset">
      <div className="fleet-form">
        {Object.entries({numero:"Número da nota",serie:"Série",emissao:"Emissão",empresa:"Empresa",garagem:"Garagem",condicao:"Condição de pagamento",observacao:"Observações",total:"Total da nota (R$)"}).map(([k,label]) =>
          <Campo key={k} label={label} tipo={k==="emissao"?"date":k==="total"?"number":"text"} step={k==="total"?"0.01":undefined}
            value={nota[k]} change={v => editar(k,v)} required={!["serie","observacao"].includes(k)} />)}
        <Selecao label="Fornecedor" value={nota.fornecedor_id} change={v => editar("fornecedor_id",v)} opcoes={opcoes(fornecedores)} required />
        <Campo label="Nota da coleta (opcional)" value={entradaColeta} change={setEntradaColeta} required={false} />
        <div><button type="button" className="fleet-secondary" onClick={localizar}>Localizar coleta</button></div>
      </div>
      {coleta && <p className="fleet-muted stock-offset">Coleta vinculada: {coleta.numero_nota}. Para lançar de forma consolidada, deixe o pneu em branco.</p>}
      <h2 className="stock-offset">Itens</h2>
      {itens.map((i,n) => <fieldset key={i.chave} className="fleet-form stock-offset" aria-label={"Item "+(n+1)}>
        <Selecao label="Categoria" value={i.categoria_id} change={v => editarLinha(setItens,i.chave,"categoria_id",v)} opcoes={opcoes(categorias)} required />
        <Campo label="Descrição" value={i.descricao} change={v => editarLinha(setItens,i.chave,"descricao",v)} />
        <Campo label="Quantidade" tipo="number" step="0.001" value={i.quantidade} change={v => editarLinha(setItens,i.chave,"quantidade",v)} />
        <Campo label="Unitário (R$)" tipo="number" step="0.0001" value={i.unitario} change={v => editarLinha(setItens,i.chave,"unitario",v)} />
        {coleta && <Selecao label="Pneu da coleta" value={i.coleta_item_id} change={v => editarLinha(setItens,i.chave,"coleta_item_id",v)}
          opcoes={coleta.itens.map(c => [c.id, c.empresa_pneu+" / "+c.numero_fogo+" · "+c.motivo_saida])} />}
        <div>{brl(centavosItem(i.quantidade,i.unitario)/100)}{" "}<button type="button" className="fleet-text-link" disabled={itens.length===1} onClick={() => setItens(rows => rows.filter(r => r.chave!==i.chave))}>Remover item</button></div>
      </fieldset>)}
      <button type="button" className="fleet-secondary stock-offset" disabled={itens.length>=500} onClick={() => setItens([...itens,itemNovo()])}>Adicionar item</button>
      <h2 className="stock-offset">Parcelas ({parcelas.length})</h2>
      {parcelas.map((p,n) => <fieldset key={p.chave} className="fleet-form stock-offset" aria-label={"Parcela "+(n+1)}>
        <Campo label={"Vencimento "+(n+1)} tipo="date" value={p.vencimento} change={v => editarLinha(setParcelas,p.chave,"vencimento",v)} />
        <Campo label={"Valor da parcela "+(n+1)} tipo="number" step="0.01" value={p.valor} change={v => editarLinha(setParcelas,p.chave,"valor",v)} />
        <div><button type="button" className="fleet-text-link" disabled={parcelas.length===1} onClick={() => setParcelas(rows => rows.filter(r => r.chave!==p.chave))}>Remover parcela</button></div>
      </fieldset>)}
      <div className="stock-actions stock-offset">
        <button type="button" className="fleet-secondary" disabled={parcelas.length>=120} onClick={() => setParcelas([...parcelas,parcelaNova()])}>Adicionar parcela</button>
        <button type="button" className="fleet-secondary" disabled={total<parcelas.length} onClick={() => setParcelas(rows => rows.map((p,n) =>
          ({...p,valor:moeda(Math.floor(total/rows.length)+(n < total%rows.length ? 1 : 0))})))}>Distribuir saldo em parcelas</button>
      </div>
      <p className="stock-offset">Itens: {brl(total/100)} · Parcelas: {brl(totalParcelas/100)}</p>
      {erro && <p className="fleet-error" role="alert">{erro}</p>}
      <button className="fleet-action stock-offset" disabled={ocupado}>Gravar nota</button>
    </form>
  </details>;
}

const filtrosIniciais = { inicio:"", fim:"", empresa:"", garagem:"", fornecedor:"", categoria:"" };
const soma = (itens,campo) => itens.reduce((s,i) => s + centavos(i[campo]),0)/100;
const proximidade = () => {
  const data = new Date(hoje()+"T00:00:00Z");
  data.setUTCDate(data.getUTCDate()+7);
  return data.toISOString().slice(0,10);
};

export default function Financeiro({ operador }) {
  const [base, setBase] = useState(null);
  const [versao,setVersao] = useState(0);
  const [filtros,setFiltros] = useState(filtrosIniciais);
  const [feedback,setFeedback] = useState("");
  const [erro,setErro] = useState("");
  const [notaAberta,setNotaAberta] = useState(null);
  const [vinculo,setVinculo] = useState(null);
  const [ocupado,setOcupado] = useState(false);
  useEffect(() => {
    let ativo = true;
    Promise.all(["fin_fornecedores","fin_categorias","fin_notas","fin_itens","fin_parcelas"].map(t => todas(t)))
      .then(([fornecedores,categorias,notas,itens,parcelas]) => { if (ativo) setBase({ fornecedores,categorias,notas,itens,parcelas }); })
      .catch(e => { if (ativo) setBase({erro:aviso(e)}); });
    return () => { ativo=false; };
  },[versao]);
  const idColeta = base?.notas?.find(n=>n.id===notaAberta)?.coleta_id;
  useEffect(() => {
    if(!idColeta) return;
    let ativo=true;
    Promise.all([
      todas("coletas","id,numero_nota,id_reformadora",q=>q.eq("id",idColeta)),
      todas("itens_coleta","id,pneu_uid,empresa_pneu,numero_fogo,data_entrega,motivo_saida",q=>q.eq("id_coleta",idColeta)),
      todas("empresas_reformadoras","id,nome"),
    ]).then(([coletas,itens,empresas])=>{
      if(!ativo)return;
      const coleta=coletas[0];
      setVinculo({idColeta,nota:coleta?.numero_nota,itens:new Map(itens.map(i=>[i.id,i])),
        reformadora:empresas.find(e=>e.id===coleta?.id_reformadora)?.nome});
    }).catch(e=>{if(ativo)setVinculo({idColeta,erro:aviso(e)});});
    return ()=>{ativo=false;};
  },[idColeta]);

  function sucesso() { setFeedback("Registro salvo."); setVersao(v => v+1); }
  async function pagar(e,id) {
    e.preventDefault(); setErro(""); setOcupado(true);
    try {
      await obter(supabase.rpc("pagar_parcela_pneu",{p_id:id,p_data:new FormData(e.currentTarget).get("data")}));
      sucesso();
    } catch(error) { setErro(aviso(error)); }
    finally { setOcupado(false); }
  }
  if (!base) return <p className="fleet-panel" role="status">Carregando financeiro…</p>;
  if (base.erro) return <p role="alert" className="fleet-error">{base.erro}</p>;
  const {fornecedores,categorias} = base;
  const fornecedor = new Map(fornecedores.map(x => [x.id,x.nome]));
  const categoria = new Map(categorias.map(x => [x.id,x]));
  const notas = base.notas.filter(n => (!filtros.inicio || n.emissao>=filtros.inicio) && (!filtros.fim || n.emissao<=filtros.fim)
    && (!filtros.empresa || n.empresa===filtros.empresa) && (!filtros.garagem || n.garagem===filtros.garagem)
    && (!filtros.fornecedor || n.fornecedor_id===filtros.fornecedor));
  const mapaNota = new Map(notas.map(n => [n.id,n]));
  const itens = base.itens.filter(i => mapaNota.has(i.nota_id) && (!filtros.categoria || filtros.categoria===i.categoria_id));
  const notasComItens = new Set(itens.map(i => i.nota_id));
  const parcelas = filtros.categoria ? [] : base.parcelas.filter(p => mapaNota.has(p.nota_id));
  const pagarLista = parcelas.filter(p => !p.pago_em);
  const porGrupo = g => itens.filter(i => categoria.get(i.categoria_id)?.grupo===g);
  function media(g) {
    const dados = porGrupo(g), unidades = dados.reduce((s,i) => s+Number(i.quantidade),0);
    return unidades ? brl(soma(dados,"total")/unidades) : "Sem dados";
  }
  const indicadores = [
    ["Despesas por emissão",brl(soma(itens,"total"))],
    ...Object.entries(grupos).filter(([g]) => g!=="outros").map(([g,n]) => [n,brl(soma(porGrupo(g),"total"))]),
    ["Recapagem média",media("recapagem")],["Conserto médio",media("conserto")],
    ...(!filtros.categoria ? [
      ["Pago",brl(soma(parcelas.filter(p=>p.pago_em),"valor"))],["A pagar",brl(soma(pagarLista,"valor"))],
      ["Vencido",brl(soma(pagarLista.filter(p=>p.vencimento<hoje()),"valor"))],
      ["Vence em até 7 dias",brl(soma(pagarLista.filter(p=>p.vencimento>=hoje() && p.vencimento<=proximidade()),"valor"))]
    ] : []),
  ];
  const agrupadores = { Mensal:(_i,n)=>n.emissao.slice(0,7), Anual:(_i,n)=>n.emissao.slice(0,4),
    Fornecedor:(_i,n)=>fornecedor.get(n.fornecedor_id), Empresa:(_i,n)=>n.empresa, Garagem:(_i,n)=>n.garagem,
    Categoria:i=>categoria.get(i.categoria_id)?.nome };
  const filtrar = (k,v) => setFiltros(f => ({...f,[k]:v}));

  return <div className="fleet-dashboard">
    <header><h1>Custos de pneus</h1><p className="fleet-muted">Valores em reais. Custos por emissão da nota e pagamentos por situação da parcela. Somente notas lançadas neste módulo; não representa todos os custos históricos.</p></header>
    {feedback && <p className="fleet-panel" role="status">{feedback}</p>}
    {operador && <><Cadastro fornecedores sucesso={sucesso} /><Cadastro sucesso={sucesso} /><Lancamento fornecedores={fornecedores} categorias={categorias} sucesso={sucesso} /></>}
    <section className="fleet-panel fleet-form">
      <Campo label="Emissão de" tipo="date" value={filtros.inicio} change={v=>filtrar("inicio",v)} required={false} />
      <Campo label="Emissão até" tipo="date" value={filtros.fim} change={v=>filtrar("fim",v)} required={false} />
      <Campo label="Empresa" value={filtros.empresa} change={v=>filtrar("empresa",v)} required={false} />
      <Campo label="Garagem" value={filtros.garagem} change={v=>filtrar("garagem",v)} required={false} />
      <Selecao label="Fornecedor" value={filtros.fornecedor} change={v=>filtrar("fornecedor",v)} opcoes={opcoes(fornecedores)} />
      <Selecao label="Categoria" value={filtros.categoria} change={v=>filtrar("categoria",v)} opcoes={opcoes(categorias)} />
    </section>
    <div className="fleet-kpis">{indicadores.map(([l,v])=><div className="fleet-kpi" key={l}><span>{l}</span><strong>{v}</strong></div>)}</div>
    {filtros.categoria && <p className="fleet-muted">Parcelas são da nota inteira; o filtro por categoria não distribui pagamentos entre itens.</p>}
    <p className="fleet-muted">CPK indisponível até confirmar custos completos e quilômetros do mesmo pneu no mesmo período.</p>
    <div className="fleet-charts">{Object.entries(agrupadores).map(([nome,agrupar]) => {
      const totais = new Map();
      for (const item of itens) {
        const grupo = agrupar(item,mapaNota.get(item.nota_id)) || "Não informado";
        totais.set(grupo,(totais.get(grupo) ?? 0)+centavos(item.total));
      }
      return <details key={nome} className="fleet-panel" open={nome==="Mensal"}><summary>{nome}</summary>
        {!totais.size ? <p className="fleet-muted">Nenhuma despesa neste recorte.</p> :
          <ul className="fleet-distribution stock-offset">{[...totais].sort(([a],[b])=>a.localeCompare(b)).map(([g,v])=>
            <li key={g}><div><span>{g}</span><strong>{brl(v/100)}</strong></div><meter min={0} max={Math.max(...totais.values())} value={v} aria-label={g} /></li>)}</ul>}
      </details>;
    })}</div>
    <section className="fleet-panel"><h2>Notas fiscais</h2>
      <div className="fleet-scroll"><table className="fleet-table"><thead><tr><th>Nota</th><th>Emissão</th><th>Fornecedor</th><th>Total da nota</th><th>Detalhes</th></tr></thead>
        <tbody>{notas.filter(n=>notasComItens.has(n.id)).sort((a,b)=>b.emissao.localeCompare(a.emissao)).map(n=><tr key={n.id}>
          <td>{n.numero}{n.serie && "/"+n.serie}</td><td>{n.emissao}</td><td>{fornecedor.get(n.fornecedor_id)}</td><td>{brl(n.total)}</td>
          <td><button className="fleet-text-link" onClick={()=>setNotaAberta(n.id)}>Abrir nota</button></td></tr>)}</tbody></table></div>
      {!notasComItens.size && <p className="fleet-muted">Nenhuma nota encontrada.</p>}
    </section>
    {notaAberta && mapaNota.has(notaAberta) && <section className="fleet-panel">
      <h2>Nota {mapaNota.get(notaAberta).numero} · {mapaNota.get(notaAberta).condicao}</h2>
      <p>{mapaNota.get(notaAberta).observacao}</p>
      {idColeta && vinculo?.idColeta===idColeta && (vinculo.erro
        ? <p role="alert" className="fleet-error">{vinculo.erro}</p>
        : <p>Coleta {vinculo.nota} · {vinculo.reformadora || "Reformadora não informada"}</p>)}
      <ul>{base.itens.filter(i=>i.nota_id===notaAberta).map(i=>{
        const c=idColeta && vinculo?.idColeta===idColeta ? vinculo.itens?.get(i.coleta_item_id) : null;
        return <li key={i.id}>{i.descricao} · {i.quantidade} × {brl(i.unitario)} · {brl(i.total)}
          {c?.pneu_uid && <>{" · "}<span>{c.empresa_pneu} / {c.numero_fogo}</span> · {c.motivo_saida} · Retorno: {c.data_entrega || "Não informado"}</>}
        </li>;
      })}</ul>
      <h3 className="stock-offset">Parcelas</h3>
      {erro && <p className="fleet-error" role="alert">{erro}</p>}
      {base.parcelas.filter(p=>p.nota_id===notaAberta).sort((a,b)=>a.ordem-b.ordem).map(p=><div key={p.id} className="stock-offset">
        <p>{p.ordem} · {p.vencimento} · {brl(p.valor)} · {p.pago_em ? "Pago em "+p.pago_em : p.vencimento<hoje() ? "Vencida" : "A pagar"}</p>
        {operador && !p.pago_em && <form className="fleet-form" onSubmit={e=>pagar(e,p.id)}>
          <label>Data de pagamento<input name="data" type="date" max={hoje()} defaultValue={hoje()} required /></label>
          <div><button className="fleet-secondary" disabled={ocupado}>Registrar pagamento</button></div>
        </form>}
      </div>)}
    </section>}
  </div>;
}
