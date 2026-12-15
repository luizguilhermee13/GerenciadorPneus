import { useState } from "react";
import { todas, aviso, exportar } from "../../services/financeiroDados";
const tipos={
 movimentos:{nome:"Movimentações confirmadas",tabela:"pneu_eventos",campos:["ocorrido_em","empresa","fogo","tipo","carro_id","posicao","observacao","responsavel"]},
 pneus:{nome:"Cadastro de pneus",tabela:"pneus",chave:"uid",campos:["Emp","Nr Pneu","marca","medida","vida","posicao","garagem","status_pneu","sulco_atual"]},
 estoque:{nome:"Conferências de estoque",tabela:"estoque_conferencias_escopo",campos:["criado_em","empresa","garagem","medida","sistema","fisico","diferenca","observacao"]},
 sucatas:{nome:"Análises de sucateamento (sem baixa física)",tabela:"pneu_analises_sucata",campos:["criado_em","empresa","fogo","estado","motivo","justificativa","decidido_em"]},
 coletas:{nome:"Histórico de itens de recapagem",tabela:"itens_coleta",campos:["id_coleta","empresa_pneu","numero_fogo","pneu_uid","status_item","motivo_saida","data_entrega","valor_reforma"]},
 notas:{nome:"Notas fiscais registradas",tabela:"fin_notas",campos:["numero","serie","emissao","empresa","garagem","fornecedor_id","total"]},
 parcelas:{nome:"Parcelas registradas",tabela:"fin_parcelas",campos:["nota_id","ordem","vencimento","valor","pago_em"]},
 km:{nome:"Quilometragem registrada",tabela:"frota_registros",filtro:"controle-km",campos:["criado_em","carro","odometro","observacao"]},
 pressao:{nome:"Pressão registrada",tabela:"frota_registros",filtro:"calibragem",campos:["criado_em","empresa","numero_fogo","pressao","observacao"]}
};
const labels={Emp:"Empresa","Nr Pneu":"Nº fogo",criado_em:"Data do registro",empresa:"Empresa",empresa_pneu:"Empresa vinculada",numero_fogo:"Nº fogo",fogo:"Nº fogo",pneu_uid:"UID confirmado",id_coleta:"ID da coleta",nota_id:"ID da nota",fornecedor_id:"ID do fornecedor",valor_reforma:"Valor da reforma",data_entrega:"Entrega",status_item:"Situação",status_pneu:"Situação",motivo_saida:"Serviço",sulco_atual:"Sulco",pago_em:"Pagamento",decidido_em:"Data do parecer",diferenca:"Diferença",odometro:"Odômetro"};
export default function RelatoriosReais({operador}){
 const [tipo,setTipo]=useState("pneus"),[busca,setBusca]=useState(""),[dados,setDados]=useState(null),[pagina,setPagina]=useState(0),[erro,setErro]=useState(""),[ocupado,setOcupado]=useState(false);
 const opcoes=Object.entries(tipos).filter(([k])=>operador||!["km","pressao"].includes(k));
 const spec=tipos[tipo];
 const filtrados=(dados??[]).filter(r=>spec.campos.some(k=>String(r[k]??"").toLocaleLowerCase("pt-BR").includes(busca.trim().toLocaleLowerCase("pt-BR"))));
 async function carregar(e){
  e.preventDefault();setErro("");setOcupado(true);setDados(null);setPagina(0);
  try{
   const cols=[...new Set([spec.chave??"id",...spec.campos.filter(k=>k!=="diferenca")])].join(",");
   const rows=await todas(spec.tabela,cols,q=>spec.filtro?q.eq("tipo",spec.filtro):q,spec.chave??"id");
   setDados(rows.map(r=>spec.tabela==="estoque_conferencias_escopo"?{...r,diferenca:r.fisico-r.sistema}:r));
  }catch(e){setErro(aviso(e));}finally{setOcupado(false);}
 }
 return <div className="fleet-dashboard"><div className="fleet-toolbar"><div><h1>Central de relatórios</h1><p>Consultas reais com exportação CSV compatível com Excel.</p></div></div>
 <p className="fleet-warning">Registros sem vínculo na recapadora não comprovam identidade individual. Notas e parcelas representam somente lançamentos do módulo financeiro.</p>
 <form className="fleet-panel fleet-form" onSubmit={carregar}><label>Relatório<select value={tipo} disabled={ocupado} onChange={e=>{setTipo(e.target.value);setDados(null);setBusca("");setPagina(0);setErro("");}}>{opcoes.map(([id,s])=><option key={id} value={id}>{s.nome}</option>)}</select></label><button className="fleet-action" disabled={ocupado}>{ocupado?"Consultando…":"Gerar relatório"}</button></form>
 {erro&&<p role="alert" className="fleet-error">{erro}</p>}
 {dados&&<section className="fleet-panel"><div className="fleet-toolbar"><label>Filtrar registros<input value={busca} onChange={e=>{setBusca(e.target.value);setPagina(0);}}/></label><button className="fleet-secondary" disabled={!filtrados.length} onClick={()=>exportar(tipo,"csv",[spec.campos.map(k=>labels[k]??k),...filtrados.map(r=>spec.campos.map(k=>r[k]))])}>Exportar CSV</button></div>
 <p>{filtrados.length} registros encontrados.</p><div className="fleet-scroll"><table className="fleet-table"><thead><tr>{spec.campos.map(k=><th key={k}>{labels[k]??k}</th>)}</tr></thead><tbody>{filtrados.slice(pagina*25,pagina*25+25).map(r=><tr key={r[spec.chave??"id"]}>{spec.campos.map(k=><td key={k}>{r[k]??"—"}</td>)}</tr>)}{!filtrados.length&&<tr><td colSpan={spec.campos.length}>Nenhum registro.</td></tr>}</tbody></table></div><div className="fleet-toolbar"><button className="fleet-secondary" disabled={!pagina} onClick={()=>setPagina(p=>p-1)}>Anterior</button><span>Página {pagina+1}</span><button className="fleet-secondary" disabled={(pagina+1)*25>=filtrados.length} onClick={()=>setPagina(p=>p+1)}>Próxima</button></div></section>}</div>;
}
