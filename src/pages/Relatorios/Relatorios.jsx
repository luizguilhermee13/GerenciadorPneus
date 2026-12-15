import { useState } from "react";
import { flushSync } from "react-dom";
import { coletar, relatorios } from "../../services/relatorios";
import { aviso, exportar } from "../../services/dadosFrota";

const titulos = { data:"Data",empresa:"Empresa",fogo:"Nº fogo",garagem:"Garagem",localizacao:"Localização",medida:"Medida",
  categoria:"Categoria",sistema:"Sistema",fisico:"Físico",diferenca:"Diferença",justificativa:"Justificativa",observacao:"Observação",
  posicao:"Posição",situacao:"Situação",marca:"Marca",vida:"Vida",sulco:"Sulco (mm)",veiculo:"Veículo",tipo:"Tipo",detalhe:"Detalhe",
  responsavel:"Responsável",nota:"Nota",serie:"Série",fornecedor:"Fornecedor",servico:"Serviço",reformadora:"Reformadora",
  retorno:"Retorno",valor:"Valor (R$)",motivo:"Motivo",regiao:"Região",km:"KM",codigo:"Código",descricao:"Descrição",
  motivo_sistema:"Motivo no sistema",quantidade:"Quantidade",unitario:"Unitário (R$)",parcela:"Parcela",vencimento:"Vencimento",pago_em:"Pago em" };
const entradas=["empresa","garagem","fogo","vida","localizacao","marca","categoria","fornecedor","situacao","veiculo"];

export default function Relatorios() {
  const [tipo,setTipo]=useState("estoque");
  const [filtros,setFiltros]=useState({});
  const [resultado,setResultado]=useState(null);
  const [pagina,setPagina]=useState(0);
  const [ocupado,setOcupado]=useState(false);
  const [erro,setErro]=useState("");
  const [imprimir,setImprimir]=useState(false);
  const spec=relatorios[tipo];
  const campos=spec.campos;
  const ativos=entradas.filter(k=>campos.includes(k));
  function alterar(k,v){setFiltros(f=>({...f,[k]:v}));setResultado(null);setPagina(0);}
  async function consultar(e) {
    e.preventDefault();
    setOcupado(true);setErro("");setResultado(null);setPagina(0);
    try{ setResultado(await coletar(tipo,filtros)); }
    catch(error){setErro(aviso(error));}
    finally{setOcupado(false);}
  }
  async function baixar(formato) {
    setErro("");setOcupado(true);
    try { await exportar(tipo,formato,[campos.map(k=>titulos[k]),...resultado.map(r=>campos.map(k=>r[k]))]); }
    catch(e){setErro(aviso(e));}
    finally{setOcupado(false);}
  }

  return <div className="fleet-dashboard">
    <header><h1>Central de relatórios</h1><p className="fleet-muted">Consulte por recorte e exporte todos os resultados.</p></header>
    <section className="fleet-panel report-controls">
      <form className="fleet-form" onSubmit={consultar}>
        <label>Relatório<select disabled={ocupado} value={tipo} onChange={e=>{setTipo(e.target.value);setFiltros({});setResultado(null);setPagina(0);setErro("");}}>
          {Object.entries(relatorios).map(([id,r])=><option value={id} key={id}>{r.nome}</option>)}
        </select></label>
        {spec.data && [["inicio","De"],["fim","Até"]].map(([k,n])=><label key={k}>{n}<input
          type="date" value={filtros[k]??""} disabled={ocupado} onChange={e=>alterar(k,e.target.value)} /></label>)}
        {ativos.map(k=><label key={k}>{titulos[k]}<input disabled={ocupado} required={spec.identificar&&["empresa","fogo"].includes(k)}
          value={filtros[k]??""} onChange={e=>alterar(k,e.target.value)} /></label>)}
        <div><button className="fleet-action" disabled={ocupado}>{ocupado?"Processando…":"Gerar relatório"}</button></div>
      </form>
    </section>
    {erro && <p className="fleet-error" role="alert">{erro}</p>}
    {resultado && <section className="fleet-panel">
      <div className="fleet-toolbar"><div><h2>{spec.nome}</h2><p role="status">{resultado.length} registro(s).</p></div>
        {!!resultado.length && <div className="stock-actions report-controls">
          <button className="fleet-secondary" disabled={ocupado} onClick={()=>baixar("csv")}>Baixar CSV</button>
          <button className="fleet-secondary" disabled={ocupado} onClick={()=>baixar("xlsx")}>Baixar Excel</button>
          <button className="fleet-secondary" onClick={()=>{flushSync(()=>setImprimir(true));window.print();setImprimir(false);}}>Imprimir / PDF</button>
        </div>}
      </div>
      {!resultado.length ? <p className="fleet-muted">Nenhum registro no recorte.</p> : <>
        <div className="fleet-scroll report-screen"><table className="fleet-table">
          <thead><tr>{campos.map(k=><th key={k}>{titulos[k]}</th>)}</tr></thead>
          <tbody>{resultado.slice(pagina*25,(pagina+1)*25).map((r,i)=><tr key={i}>{campos.map(k=><td key={k}>{r[k]??"—"}</td>)}</tr>)}</tbody>
        </table></div>
        <div className="stock-actions stock-offset report-controls">
          <button className="fleet-secondary" disabled={!pagina} onClick={()=>setPagina(p=>p-1)}>Anterior</button>
          <button className="fleet-secondary" disabled={(pagina+1)*25>=resultado.length} onClick={()=>setPagina(p=>p+1)}>Próxima</button>
        </div>
        {imprimir && <table className="fleet-table report-print"><thead><tr>{campos.map(k=><th key={k}>{titulos[k]}</th>)}</tr></thead>
          <tbody>{resultado.map((r,i)=><tr key={i}>{campos.map(k=><td key={k}>{r[k]??"—"}</td>)}</tr>)}</tbody>
        </table>}
      </>}
    </section>}
  </div>;
}
