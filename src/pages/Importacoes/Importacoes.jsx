import { useEffect, useMemo, useRef, useState } from "react";
import { supabase } from "../../services/supabaseClient";
import { aviso, centavos, centavosItem, exportar, hoje, obter, todas } from "../../services/dadosFrota";
import { chaveRegistro, esquemas, lerArquivo, sugerir, validarLinhas } from "../../services/importacao";

async function validarBanco(tipo, revisao) {
  const linhas = revisao.filter(r => !r.erros.length);
  const consulta = (tabela,campo,keys,cols) => Promise.all(Array.from({length:Math.ceil(keys.length/50)},(_,i) =>
    todas(tabela,cols,q=>q.in(campo,keys.slice(i*50,(i+1)*50)),tabela==="pneus"?"uid":"id"))).then(x=>x.flat());
  const unicos = arr => [...new Set(arr.filter(Boolean))];
  if (tipo==="pneus") {
    const [pares,uids] = await Promise.all([
      consulta("pneus","Nr Pneu",unicos(linhas.map(l=>l.registro.fogo)),'uid,"Emp","Nr Pneu"'),
      consulta("pneus","uid",unicos(linhas.map(({registro:r})=>r.uid||r.empresa+"-"+r.fogo)),"uid"),
    ]);
    const chaves = new Set(pares.map(p=>chaveRegistro({empresa:p.Emp,fogo:p["Nr Pneu"]},["empresa","fogo"])));
    const existentes = new Set(uids.map(p=>p.uid));
    for (const {registro:r,erros} of linhas) {
      if (chaves.has(chaveRegistro(r,["empresa","fogo"])) || existentes.has(r.uid||r.empresa+"-"+r.fogo)) erros.push("Pneu ou UID já cadastrado");
    }
  } else if (tipo==="carros") {
    const carros = await consulta("carros","numero_carro",unicos(linhas.map(l=>l.registro.prefixo)),"id,numero_carro");
    const prefixos = new Set(carros.map(c=>c.numero_carro));
    for (const {registro,erros} of linhas) if (prefixos.has(registro.prefixo)) erros.push("Prefixo já cadastrado");
  } else if (tipo==="notas") {
    const [fornecedores,categorias,notas] = await Promise.all([
      todas("fin_fornecedores","id,nome"),todas("fin_categorias","id,nome"),
      consulta("fin_notas","numero",unicos(linhas.map(l=>l.registro.numero)),"id,numero,serie,empresa,fornecedor_id"),
    ]);
    const f = new Map(fornecedores.map(d=>[d.nome.toLowerCase(),d.id]));
    const c = new Set(categorias.map(d=>d.nome.toLowerCase()));
    const ids = new Set(notas.map(n=>JSON.stringify([n.empresa,n.fornecedor_id,n.serie,n.numero])));
    for (const {registro:r,erros} of linhas) {
      const fornecedor = f.get(r.fornecedor.toLowerCase());
      if (!fornecedor || !c.has(r.categoria.toLowerCase())) erros.push("Fornecedor ou categoria não cadastrados");
      if (ids.has(JSON.stringify([r.empresa,fornecedor,r.serie ?? "",r.numero]))) erros.push("Nota já cadastrada");
      if (centavos(r.total)!==centavosItem(r.quantidade,r.unitario)) erros.push("Total diferente do item");
    }
  } else {
    const [pneus,carros] = await Promise.all([
      consulta("pneus","Nr Pneu",unicos(linhas.map(l=>l.registro.fogo)),'uid,"Emp","Nr Pneu"'),
      consulta("carros","numero_carro",unicos(linhas.map(l=>l.registro.prefixo)),"id,numero_carro"),
    ]);
    // Montagens have pneu_uid as primary key.
    const montagens = (await Promise.all(Array.from({length:Math.ceil(pneus.length/50)},(_,i)=>
      todas("pneu_montagens","pneu_uid,carro_id,posicao",q=>q.in("pneu_uid",pneus.slice(i*50,(i+1)*50).map(p=>p.uid)),"pneu_uid")))).flat();
    const v = new Map(carros.map(c=>[c.id,c.numero_carro]));
    const m = new Map(montagens.map(t=>[t.pneu_uid,t]));
    const chaves = new Set(pneus.filter(p=>m.has(p.uid)).map(p=>JSON.stringify([p.Emp,p["Nr Pneu"],v.get(m.get(p.uid).carro_id),m.get(p.uid).posicao])));
    for (const {registro:r,erros} of linhas) {
      if (!chaves.has(JSON.stringify([r.empresa,r.fogo,r.prefixo,r.posicao]))) erros.push("Montagem não confirmada");
    }
  }
  return revisao;
}

export default function Importacoes({ operador }) {
  const [tipo,setTipo] = useState("pneus");
  const [arquivo,setArquivo] = useState("");
  const [abas,setAbas] = useState([]);
  const [indice,setIndice] = useState(0);
  const [linhaCab,setLinhaCab] = useState(1);
  const [mapa,setMapa] = useState({});
  const [revisao,setRevisao] = useState(null);
  const [confirmar,setConfirmar] = useState(false);
  const [ocupado,setOcupado] = useState(false);
  const [erro,setErro] = useState("");
  const [mensagem,setMensagem] = useState("");
  const [historico,setHistorico] = useState(null);
  const [versao,setVersao] = useState(0);
  const leitura = useRef(0);
  const aba = abas[indice];
  const esquema = esquemas[tipo];
  const campos = useMemo(()=>[...esquema.obrig,...esquema.extras],[esquema]);
  const cab = aba?.linhas?.[linhaCab-1] ?? [];
  const chaves = Object.fromEntries(campos.map(k=>[k,mapa[k] ?? sugerir(k,cab)]));
  const erros = revisao?.filter(l=>l.erros.length) ?? [];

  useEffect(()=>{
    let ativo=true;
    obter(supabase.from("frota_importacoes").select("id,tipo,arquivo,quantidade,criado_em").order("criado_em",{ascending:false}).order("id").limit(50))
      .then(data=>{if(ativo)setHistorico({data});})
      .catch(e=>{if(ativo)setHistorico({erro:aviso(e)});});
    return ()=>{ativo=false;};
  },[versao]);

  function invalidar() { setMapa({}); setRevisao(null); setConfirmar(false); setErro(""); }
  async function abrir(file) {
    const id=++leitura.current;
    invalidar();setMensagem("");setAbas([]);setArquivo("");setIndice(0);setLinhaCab(1);
    if(!file) return;
    setOcupado(true);
    try {
      const dados = await lerArquivo(file);
      if(id===leitura.current){setAbas(dados);setArquivo(file.name);}
    } catch(e) {if(id===leitura.current)setErro(aviso(e));}
    finally{if(id===leitura.current)setOcupado(false);}
  }
  async function validar() {
    setOcupado(true);setErro("");setMensagem("");setConfirmar(false);setRevisao(null);
    try {
      if(esquema.obrig.some(k=>chaves[k]<0)) throw Error("Mapeie todos os campos obrigatórios.");
      const selecionadas = Object.values(chaves).filter(i=>i>=0);
      if(new Set(selecionadas).size!==selecionadas.length) throw Error("Mapeie colunas diferentes para cada campo.");
      const linhas = aba.linhas.slice(linhaCab).filter(l=>l.some(v=>v!==null && v!==""));
      if(!linhas.length) throw Error("Sem registros após o cabeçalho.");
      setRevisao(await validarBanco(tipo,validarLinhas(tipo,linhas,chaves,hoje())));
    } catch(e){setErro(aviso(e));}
    finally{setOcupado(false);}
  }
  async function importar() {
    if(!confirmar||!revisao||erros.length)return;
    setOcupado(true);setErro("");setMensagem("");
    try {
      await obter(supabase.rpc("importar_lote_frota",{p_tipo:tipo,p_arquivo:arquivo,p_linhas:revisao.map(r=>r.registro)}));
      setMensagem(revisao.length+" registro(s) importado(s).");setRevisao(null);setConfirmar(false);setVersao(v=>v+1);
    } catch(e){setErro(aviso(e));}
    finally{setOcupado(false);}
  }

  return <div className="fleet-dashboard">
    <header><h1>Importação de arquivos</h1><p className="fleet-muted">Mapeie e valide até 500 registros antes de confirmar o lote.</p></header>
    {mensagem && <p role="status" className="fleet-panel">{mensagem}</p>}
    {erro && <p role="alert" className="fleet-error">{erro}</p>}
    {operador && <section className="fleet-panel">
      <div className="fleet-form">
        <label>Tipo de importação<select disabled={ocupado} value={tipo} onChange={e=>{setTipo(e.target.value);invalidar();}}>
          {Object.entries(esquemas).map(([k,s])=><option key={k} value={k}>{s.nome}</option>)}
        </select></label>
        <label>Arquivo CSV ou Excel<input type="file" accept=".csv,.xlsx" onChange={e=>abrir(e.target.files[0])} disabled={ocupado} /></label>
        <div className="stock-actions"><a className="fleet-text-link" href="/exemplos/pneus.csv" download>Exemplo CSV</a>
          <a className="fleet-text-link" href="/exemplos/importacoes.xlsx" download>Exemplo Excel</a></div>
      </div>
      {tipo==="notas" && <p className="fleet-muted">Uma linha por nota, com um item e uma parcela. Para notas detalhadas, use Custos.</p>}
      {["sulco","calibragem"].includes(tipo) && <p className="fleet-muted">Somente medições do dia para o pneu já montado na posição informada.</p>}
      {abas.length>0 && <div className="fleet-form stock-offset">
        <label>Aba<select disabled={ocupado} value={indice} onChange={e=>{setIndice(Number(e.target.value));setLinhaCab(1);invalidar();}}>
          {abas.map((a,i)=><option value={i} key={a.nome}>{a.nome}</option>)}
        </select></label>
        <label>Linha do cabeçalho<input type="number" min="1" max={Math.max(1,aba?.linhas?.length ?? 0)}
          value={linhaCab} disabled={ocupado} onChange={e=>{setLinhaCab(Math.max(1,Number(e.target.value)));invalidar();}} /></label>
      </div>}
      {aba?.erro && <p className="fleet-error" role="alert">{aba.erro}</p>}
      {!!cab.length && <>
        <div className="fleet-form stock-offset">
          {campos.map(k=><label key={k}>{k}{esquema.obrig.includes(k)?" *":""}<select value={chaves[k]} disabled={ocupado} onChange={e=>{
            setMapa({...mapa,[k]:Number(e.target.value)});setRevisao(null);setConfirmar(false);
          }}><option value={-1}>Sem coluna</option>{cab.map((c,i)=><option value={i} key={i}>{typeof c==="symbol"?"Fórmula":c || "Coluna vazia"} ({i+1})</option>)}</select></label>)}
        </div>
        <button className="fleet-action stock-offset" disabled={ocupado} onClick={validar}>Validar arquivo</button>
      </>}
      {revisao && <div className="stock-offset">
        <h2>Prévia da validação</h2>
        <p>{revisao.length-erros.length} válidos · {erros.length} com inconsistências.</p>
        <div className="fleet-scroll"><table className="fleet-table"><thead><tr><th>Registro</th><th>Valores mapeados</th><th>Validação</th></tr></thead>
          <tbody>{revisao.slice(0,20).map(r=><tr key={r.i}><td>{r.i+1}</td>
            <td>{Object.entries(r.registro).map(([k,v])=>k+": "+(v??"—")).join(" · ")}</td>
            <td>{r.erros.join("; ")||"Válido"}</td></tr>)}</tbody></table></div>
        {!!erros.length && <button className="fleet-secondary stock-offset" onClick={()=>exportar("inconsistencias","csv",
          [["Registro","Motivo"],...erros.map(r=>[r.i+1,r.erros.join("; ")])])}>Baixar inconsistências</button>}
        {!erros.length && <div className="stock-actions stock-offset">
          <label><input type="checkbox" checked={confirmar} onChange={e=>setConfirmar(e.target.checked)} /> Confirmo a gravação do lote</label>
          <button className="fleet-action" disabled={ocupado||!confirmar} onClick={importar}>Importar registros</button>
        </div>}
      </div>}
    </section>}
    <section className="fleet-panel"><h2>Histórico dos últimos 50 lotes</h2>
      {historico?.erro ? <p role="alert" className="fleet-error">{historico.erro}</p> : !historico ? <p role="status">Carregando…</p> :
        !historico.data.length ? <p className="fleet-muted">Nenhum lote gravado.</p> : <ul>{historico.data.map(l=><li key={l.id}>
          {new Date(l.criado_em).toLocaleString("pt-BR")} · {esquemas[l.tipo]?.nome} · {l.arquivo} · {l.quantidade} registro(s)
        </li>)}</ul>}
    </section>
  </div>;
}
