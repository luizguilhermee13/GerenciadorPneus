import { useEffect,useRef,useState } from "react";
import { consultarLogisticaEscopo,consultarItensColetaEscopo,transferirPneuEscopo,enviarColetaEscopo,retornarColetaEscopo,importarLoteEscopo,reverterLoteEscopo,prepararCSVImportacaoEscopo,prepararLinhasImportacaoEscopo,lerAbasImportacaoEscopo,tiposImportacaoEscopo,cabecalhoImportacaoEscopo } from "../../services/logisticaEscopo.js";
import { hojeOperacional } from "../../services/estornosEscopo.js";
import PaginacaoEscopo from "./PaginacaoEscopo.jsx";

const titulos={transferencias:"Transferências entre garagens",reformadora:"Reformadora",importacoes:"Importações segregadas"};
function Tabela({colunas,linhas}){
  return linhas.length?<div className="fleet-scroll"><table className="fleet-table"><thead><tr>{colunas.map(c=><th scope="col" key={c}>{c}</th>)}</tr></thead><tbody>{linhas.map(l=><tr key={l.id}>{l.valores.map((v,i)=><td key={i}>{v??"—"}</td>)}</tr>)}</tbody></table></div>:<p className="fleet-muted">Nenhum registro nesta página.</p>;
}
function useGravacao(concluir){
  const [ocupado,setOcupado]=useState(false),[erro,setErro]=useState("");
  const trava=useRef(false),anterior=useRef(null);
  async function gravar(campos,acao){
    if(trava.current)return;
    trava.current=true;setOcupado(true);setErro("");
    const assinatura=JSON.stringify(campos);
    const id=anterior.current?.assinatura===assinatura?anterior.current.id:crypto.randomUUID();
    anterior.current={assinatura,id};
    try{await acao({...campos,id:campos.id??id});concluir();}
    catch(e){setErro(e.message);}
    finally{trava.current=false;setOcupado(false);}
  }
  return {ocupado,erro,gravar};
}
function Formulario({cliente,chave,modulo,dados,editor,fechar,concluir}){
  const [fogo,setFogo]=useState(""),[destino,setDestino]=useState(""),[motivo,setMotivo]=useState(""),[nota,setNota]=useState(""),[data,setData]=useState(hojeOperacional),[sulco,setSulco]=useState(""),[tipo,setTipo]=useState(()=>tiposImportacaoEscopo(dados.perfil)[0]??"pneus"),[arquivo,setArquivo]=useState(""),[csv,setCsv]=useState("");
  const {ocupado,erro,gravar}=useGravacao(concluir);
  const [previa,setPrevia]=useState(null),[erroPrevia,setErroPrevia]=useState("");
  const [abas,setAbas]=useState([]),[aba,setAba]=useState(""),[lendo,setLendo]=useState(false);
  const retorno=editor.item,reversao=editor.lote;
  async function selecionarArquivo(e){
    const f=e.target.files?.[0];
    setPrevia(null);setErroPrevia("");setAbas([]);setAba("");setCsv("");setArquivo("");
    if(!f)return;
    setLendo(true);
    try{
      const lidas=await lerAbasImportacaoEscopo(f);
      setAbas(lidas);setAba(lidas[0].nome);setArquivo(f.name);
    }catch(err){setErroPrevia(err.message||"Arquivo inválido.");}
    finally{setLendo(false);}
  }
  function preparar(){
    setErroPrevia("");setPrevia(null);
    try{
      const planilha=abas.find(a=>a.nome===aba);
      if(planilha?.erro)throw Error(planilha.erro);
      setPrevia(planilha?prepararLinhasImportacaoEscopo(tipo,planilha.linhas,dados.empresa):prepararCSVImportacaoEscopo(tipo,csv,dados.empresa));
    }catch{setErroPrevia("Arquivo inválido. Confira cabeçalho, campos e limite de 500 linhas.");}
  }
  const importando=modulo==="importacoes"&&!reversao;
  const enviando=modulo==="reformadora"&&!retorno;
  const titulo=retorno?"Registrar retorno":reversao?"Solicitar reversão":importando?"Importar registros":enviando?"Enviar coleta":"Transferir pneu";
  function salvar(e){
    e.preventDefault();
    if(retorno)return gravar({coleta:retorno.coleta_id,data,linhas:[{id:retorno.id,sulco:Number(sulco)}]},p=>retornarColetaEscopo(cliente,chave,p));
    if(reversao)return gravar({id:reversao.id,motivo},p=>reverterLoteEscopo(cliente,chave,p));
    if(importando){
      if(!previa?.length||previa.some(r=>r.erros.length))return;
      return gravar({tipo,arquivo,linhas:previa.map(r=>r.registro)},p=>importarLoteEscopo(cliente,chave,p));
    }
    if(enviando)return gravar({reformadora:Number(destino),nota,data,linhas:[{fogo,motivo}]},p=>enviarColetaEscopo(cliente,chave,p));
    return gravar({destino:Number(destino),fogo,motivo},p=>transferirPneuEscopo(cliente,chave,p));
  }
  return <form className="fleet-panel fleet-form stock-offset" onSubmit={salvar}>
    <h2 className="fleet-form-full">{titulo}</h2>
    {(erro||erroPrevia)&&<p role="alert" className="fleet-error fleet-form-full">{erro||erroPrevia}</p>}
    {reversao?<><p className="fleet-warning fleet-form-full">Reversão de cadastro sintético ainda não utilizado. O servidor confirma a elegibilidade; o histórico permanece.</p><label>Motivo<input aria-label="Motivo" required maxLength={500} value={motivo} onChange={e=>setMotivo(e.target.value)} disabled={ocupado}/></label></>:
    importando?<><label>Tipo de importação<select aria-label="Tipo de importação" disabled={ocupado||lendo} value={tipo} onChange={e=>{setTipo(e.target.value);setPrevia(null);}}>{tiposImportacaoEscopo(dados.perfil).map(t=><option key={t} value={t}>{{pneus:"Pneus",carros:"Veículos",sulco:"Sulcos",calibragem:"Calibragens",notas:"Notas financeiras"}[t]}</option>)}</select></label>
      <label>Arquivo CSV ou XLSX<input aria-label="Arquivo CSV ou XLSX" type="file" accept=".csv,.xlsx" disabled={ocupado||lendo} onChange={selecionarArquivo}/></label>
      <label>Nome do arquivo<input aria-label="Nome do arquivo" required maxLength={255} value={arquivo} onChange={e=>{setArquivo(e.target.value);setPrevia(null);}} disabled={ocupado||lendo}/></label>
      <p className="fleet-muted fleet-form-full">Cabeçalho: {cabecalhoImportacaoEscopo(tipo)}. Empresa obrigatória. Até 500 registros por lote e 3 MB por arquivo. A validação final de vínculos, catálogo e duplicidade ocorre no servidor.</p>
      {lendo&&<p role="status">Lendo arquivo…</p>}
      {abas.length?<><label>Aba<select aria-label="Aba" value={aba} disabled={ocupado||lendo} onChange={e=>{setAba(e.target.value);setPrevia(null);}}>{abas.map(a=><option key={a.nome}>{a.nome}</option>)}</select></label><button type="button" className="fleet-secondary" disabled={ocupado||lendo} onClick={()=>{setAbas([]);setAba("");setPrevia(null);}}>Usar CSV colado</button></>:
      <label className="fleet-form-full">Conteúdo CSV<textarea aria-label="Conteúdo CSV" required rows={5} value={csv} onChange={e=>{setCsv(e.target.value);setPrevia(null);}} disabled={ocupado||lendo}/></label>}
      <button type="button" className="fleet-secondary" onClick={preparar} disabled={ocupado||lendo}>Validar prévia</button>
      {previa&&<div className="fleet-form-full"><p role="status">{previa.length} registro(s) · {previa.filter(r=>r.erros.length).length} com erro</p><Tabela colunas={["Registro","Validação"]} linhas={previa.map((r,i)=>({id:i,valores:[Object.values(r.registro).join(" · "),r.erros.join("; ")||"Válido"]}))}/></div>}</>:
    retorno?<><p className="fleet-form-full">Fogo {retorno.fogo} · retorno ao estoque da mesma garagem, sem alterar a vida.</p><label>Sulco de retorno (mm)<input aria-label="Sulco de retorno (mm)" type="number" required min="0" max="999.999" step="0.001" value={sulco} onChange={e=>setSulco(e.target.value)} disabled={ocupado}/></label></>:
    <><label>Pneu<select aria-label="Pneu" required value={fogo} onChange={e=>setFogo(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{dados.pneus.map(p=><option key={p.uid} value={p.fogo}>{p.fogo} · {p.vida??"—"}</option>)}</select></label>
    <label>{enviando?"Reformadora":"Garagem de destino"}<select aria-label={enviando?"Reformadora":"Garagem de destino"} required value={destino} onChange={e=>setDestino(e.target.value)} disabled={ocupado}><option value="">Selecione</option>{dados.opcoes.map(o=>{const id=enviando?o.id:o.garagem_id;return <option key={id} value={id}>{id}</option>;})}</select></label>
    {enviando?<><label>Número da nota<input aria-label="Número da nota" required maxLength={100} value={nota} onChange={e=>setNota(e.target.value)} disabled={ocupado}/></label><label>Motivo do envio<select aria-label="Motivo do envio" required value={motivo} onChange={e=>setMotivo(e.target.value)} disabled={ocupado}><option value="">Selecione</option><option value="REFORMA">Reforma</option><option value="CONSERTO">Conserto</option></select></label></>:<label>Motivo<input aria-label="Motivo" required maxLength={500} value={motivo} onChange={e=>setMotivo(e.target.value)} disabled={ocupado}/></label>}</>}
    {(retorno||enviando)&&<label>Data<input aria-label="Data" type="date" required max={hojeOperacional()} value={data} onChange={e=>setData(e.target.value)} disabled={ocupado}/></label>}
    <div className="fleet-form-full stock-actions"><button className="fleet-action" disabled={ocupado||lendo||(importando&&(!previa?.length||previa.some(r=>r.erros.length)))}>{ocupado?"Registrando…":"Confirmar"}</button><button type="button" className="fleet-secondary" disabled={ocupado||lendo} onClick={fechar}>Voltar</button></div>
  </form>;
}
function Itens({cliente,chave,coleta,limite,bloqueado,abrirRetorno}){
  const [offset,setOffset]=useState(0),[resultado,setResultado]=useState(null),[versao,setVersao]=useState(0);
  useEffect(()=>{
    let ativo=true;
    consultarItensColetaEscopo(cliente,chave,coleta.id,{limite,offset}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return()=>{ativo=false;};
  },[cliente,chave,coleta.id,limite,offset,versao]);
  if(!resultado)return <p role="status">Carregando itens…</p>;
  if(resultado.erro)return <><p role="alert">Itens indisponíveis.</p><button type="button" onClick={()=>{setResultado(null);setVersao(v=>v+1);}}>Tentar novamente</button></>;
  return <><h2>Itens da coleta {coleta.numero_nota}</h2><Tabela colunas={["Fogo","Motivo","Situação","Sulco","Ação"]} linhas={resultado.data.map(i=>({id:i.id,valores:[i.fogo,i.motivo,i.status,i.sulco,coleta.retorno_habilitado&&i.status==="NA REFORMADORA"?<button type="button" className="fleet-secondary" disabled={bloqueado} onClick={()=>abrirRetorno(i)}>Registrar retorno</button>:"—"]}))}/><PaginacaoEscopo titulo="Itens" offset={offset} limite={limite} quantidade={resultado.data.length} bloqueado={bloqueado} mudar={n=>{setResultado(null);setOffset(n);}}/></>;
}
export default function LogisticaEscopo({cliente,chave,modulo,limite=20}){
  const [paginas,setPaginas]=useState({offset:0,offsetPneus:0,offsetReformadoras:0}),[resultado,setResultado]=useState(null),[versao,setVersao]=useState(0),[editor,setEditor]=useState(null),[coleta,setColeta]=useState(null),[mensagem,setMensagem]=useState("");
  function atualizar(salvo=false){setResultado(null);setEditor(null);setColeta(null);setPaginas({offset:0,offsetPneus:0,offsetReformadoras:0});setMensagem(salvo?"Ação registrada no ambiente de teste.":"");setVersao(v=>v+1);}
  function mudar(campo,n){setResultado(null);setColeta(null);setPaginas(p=>({...p,[campo]:n}));}
  useEffect(()=>{
    let ativo=true;
    consultarLogisticaEscopo(cliente,chave,modulo,{limite,...paginas}).then(data=>{if(ativo)setResultado({data});},()=>{if(ativo)setResultado({erro:true});});
    return()=>{ativo=false;};
  },[cliente,chave,modulo,limite,paginas,versao]);
  if(!resultado)return <p role="status">Carregando logística…</p>;
  if(resultado.erro)return <><p role="alert" className="fleet-error">Consulta indisponível ou acesso não autorizado.</p><button className="fleet-secondary" onClick={()=>atualizar()}>Tentar novamente</button></>;
  const d=resultado.data,operador=d.perfil==="operador";
  const colunas=modulo==="transferencias"?["Fogo","Movimento","Data"]:modulo==="reformadora"?["Nota","Envio","Reformadora","Situação","Itens"]:["Arquivo","Tipo","Registros","Estado","Ação"];
  const linhas=d.historico.map(r=>({id:r.id??r.transferencia_id+"-"+r.lado,valores:modulo==="transferencias"?[r.fogo,r.lado==="entrada"?"Entrada":"Saída",r.ocorrido_em]:modulo==="reformadora"?[r.numero_nota,r.data_envio,r.reformadora_id,r.status,<button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setColeta(r)}>Ver itens</button>]:[r.arquivo,r.tipo,r.quantidade,r.revertido_em?"Revertido":"Registrado",r.reversao_solicitavel?<button type="button" className="fleet-secondary" disabled={!!editor} onClick={()=>setEditor({lote:r})}>Solicitar reversão</button>:"—"]}));
  return <><div className="fleet-toolbar"><h2>{titulos[modulo]}</h2><button className="fleet-secondary" disabled={!!editor} onClick={()=>atualizar()}>Atualizar fila</button></div>
    <p className="fleet-muted">Ambiente de teste. Consultas por empresa e garagem, sem dados simulados na API.</p>
    {mensagem&&<p role="status">{mensagem}</p>}
    {(operador||(modulo==="importacoes"&&d.perfil==="financeiro"))&&<><button type="button" className="fleet-action" disabled={!!editor||(modulo!=="importacoes"&&(!d.pneus.length||!d.opcoes.length))} onClick={()=>setEditor({novo:true})}>{modulo==="transferencias"?"Nova transferência":modulo==="reformadora"?"Nova coleta":"Nova importação"}</button>
    {modulo!=="importacoes"&&<PaginacaoEscopo titulo="Pneus disponíveis" offset={paginas.offsetPneus} limite={limite} quantidade={d.pneus.length} bloqueado={!!editor} mudar={n=>mudar("offsetPneus",n)}/>}
    {modulo==="reformadora"&&<PaginacaoEscopo titulo="Reformadoras" offset={paginas.offsetReformadoras} limite={limite} quantidade={d.opcoes.length} bloqueado={!!editor} mudar={n=>mudar("offsetReformadoras",n)}/>}</>}
    <Tabela colunas={colunas} linhas={linhas}/>
    <PaginacaoEscopo titulo="Histórico" offset={paginas.offset} limite={limite} quantidade={d.historico.length} bloqueado={!!editor} mudar={n=>mudar("offset",n)}/>
    {coleta&&<Itens key={coleta.id} cliente={cliente} chave={chave} coleta={coleta} limite={limite} bloqueado={!!editor} abrirRetorno={item=>setEditor({item})}/>}
    {editor&&<Formulario cliente={cliente} chave={chave} modulo={modulo} dados={d} editor={editor} fechar={()=>setEditor(null)} concluir={()=>atualizar(true)}/>}
  </>;
}
