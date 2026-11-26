import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { Disc3, BusFront, Wrench, Package, RefreshCw, ArrowUpRight } from "lucide-react";
import { supabase } from "../../services/supabaseClient";

const faixas = [["alto","Alto","#009999"],["mediano","Mediano","#4880d2"],["alerta","Alerta","#d89022"],["liso","Liso","#c45356"]];
const numero = valor => valor == null ? "—" : Number(valor).toLocaleString("pt-BR");

export default function TelaInicial() {
  const [versao, atualizar] = useState(0);
  const [dados, setDados] = useState({});
  const [carregando, setCarregando] = useState(true);
  useEffect(() => {
    let atual = true;
    async function carregar() {
      setCarregando(true);
      const [pneus,carros,sulco,coletas] = await Promise.all([
        supabase.from("contagem_pneus_view").select("total,reforma,estoque").single(),
        supabase.from("carros").select("id",{head:true,count:"exact"}),
        supabase.from("estatisticas_sulco_view").select("alto,mediano,alerta,liso").single(),
        supabase.from("coletas").select("id,numero_nota,data_envio,status").order("data_envio",{ascending:false,nullsFirst:false}).order("id").limit(3)
      ]);
      if (atual) {
        setDados({pneus:pneus.data, carros:carros.count, sulco:sulco.data, coletas:coletas.data,
          falha:[pneus,carros,sulco,coletas].some(r=>r.error)});
        setCarregando(false);
      }
    }
    carregar().catch(() => { if(atual){setDados({falha:true});setCarregando(false);} });
    return () => { atual=false; };
  },[versao]);
  const cards = [
    ["Pneus cadastrados",dados.pneus?.total,Disc3,"/pneus/busca"],
    ["Veículos",dados.carros,BusFront,"/carros"],
    ["Em estoque",dados.pneus?.estoque,Package,"/pneus"],
    ["Em reforma",dados.pneus?.reforma,Wrench,"/reformadora"]
  ];
  const soma = faixas.reduce((n,[id])=>n+Number(dados.sulco?.[id] || 0),0);
  return <main className="frota-dashboard" aria-busy={carregando}>
    <div className="frota-titulo"><h1>Resumo da frota</h1><button disabled={carregando} onClick={()=>atualizar(v=>v+1)}><RefreshCw size={16}/>{carregando?"Atualizando…":"Atualizar"}</button></div>
    {dados.falha && <p role="status">Alguns dados estão indisponíveis. Use Atualizar para tentar novamente.</p>}
    <div className="frota-metricas">{cards.map(([label,valor,Icon,url])=>
      <Link key={label} to={url}><span className="frota-icone"><Icon size={20}/></span><small>{label}</small><strong>{numero(valor)}</strong></Link>
    )}</div>
    <div className="frota-paineis">
      <section className="frota-card"><h2>Condição dos pneus</h2><p>Distribuição por faixa de sulco</p>
        {faixas.map(([id,label,cor])=><div key={id} className="frota-faixa"><span>{label}</span><strong>{numero(dados.sulco?.[id])}</strong><div><i style={{background:cor,width:(soma?100*Number(dados.sulco[id])/soma:0)+"%"}}/></div></div>)}
      </section>
      <section className="frota-card"><h2>Últimas coletas</h2><p>Envios para a recapadora</p>
        <div className="frota-tabela"><table><thead><tr><th>Data</th><th>Nota</th><th>Status</th></tr></thead><tbody>
          {dados.coletas?.map(c=><tr key={c.id}><td>{c.data_envio?.split("-").reverse().join("/") || "—"}</td><td>{c.numero_nota}</td><td>{c.status}</td></tr>)}
        </tbody></table></div>
        {!dados.coletas?.length && <p>{carregando?"Carregando…":dados.coletas?"Nenhuma coleta registrada.":"Consulta indisponível."}</p>}
        <Link className="frota-link" to="/reformadora/consultar">Consultar coletas <ArrowUpRight size={15}/></Link>
      </section>
    </div>
  </main>;
}
