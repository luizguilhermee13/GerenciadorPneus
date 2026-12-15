import { useEffect,useState } from "react";
import { Link,useParams,useNavigate } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
const campos=[["Emp","Empresa"],["Nr Pneu","Nº fogo"],["dot","DOT"],["marca","Marca"],["medida","Medida"],["desenho","Desenho"],["vida","Vida atual"],["sulco_atual","Sulco (mm)","number"],["km_rodada","KM rodada","number"],["data_entrada","Data de entrada","date"],["posicao","Posição"],["localizacao","Localização"],["garagem","Garagem"],["centro_custo","Centro de custo"],["status_pneu","Situação"]];
const inicial=Object.fromEntries(campos.map(([k])=>[k,k==="dot"?"0000":""]));
export default function AtualizarCadastro(){
  const {empresa,fogo}=useParams();
  const editando=empresa!==undefined&&fogo!==undefined;
  const navigate=useNavigate();
  const [dados,setDados]=useState(inicial);
  const [uid,setUid]=useState(null);
  const [carregando,setCarregando]=useState(editando);
  const [salvando,setSalvando]=useState(false);
  const [erro,setErro]=useState("");
  useEffect(()=>{
    let ativo=true;
    setErro("");setUid(null);setDados(inicial);setCarregando(editando);
    if(!editando)return;
    supabase.from("pneus").select("*").eq("Emp",empresa).eq("Nr Pneu",fogo).maybeSingle().then(({data,error})=>{
      if(!ativo)return;
      if(error||!data)setErro(error?.message||"Pneu não encontrado.");
      else {setDados(data);setUid(data.uid);}
      setCarregando(false);
    },e=>{if(ativo){setErro(e.message);setCarregando(false);}});
    return()=>{ativo=false;};
  },[empresa,fogo,editando]);
  async function salvar(e){
    e.preventDefault();if(salvando)return;setErro("");setSalvando(true);
    try{
      const registro=Object.fromEntries(campos.map(([k,,tipo])=>{
        const valor=String(dados[k]??"").trim();
        return [k,valor===""?null:tipo==="number"?Number(valor):valor];
      }));
      if(!registro["Emp"]||!registro["Nr Pneu"])throw new Error("Informe empresa e número de fogo.");
      if(!registro.dot)registro.dot="0000";
      for (const campo of ["sulco_atual","km_rodada"]) {
        if (registro[campo] !== null && (!Number.isFinite(registro[campo]) || registro[campo] < 0)) throw new Error("Sulco e KM devem ser números não negativos.");
      }
      if(editando){
        if(!uid)throw new Error("Registro não carregado.");
        delete registro["Emp"];delete registro["Nr Pneu"];
      }else{registro.uid=registro["Emp"]+"-"+registro["Nr Pneu"];if(!registro.data_entrada)delete registro.data_entrada;}
      const q=editando?supabase.from("pneus").update(registro).eq("uid",uid):supabase.from("pneus").insert(registro);
      const {data,error}=await q.select("uid").single();
      if(error||!data)throw error||new Error("Nenhum registro gravado.");
      navigate("/pneus/busca", { replace: true, state: {
        mensagem: editando ? "Pneu atualizado com sucesso." : "Pneu cadastrado com sucesso.",
      } });
    }catch(e){setErro(e.message||"Não foi possível salvar.");}finally{setSalvando(false);}
  }
  return <div className="fleet-dashboard"><div className="fleet-toolbar"><h1>{editando?"Editar pneu":"Cadastrar pneu"}</h1><Link className="fleet-secondary" to="/pneus/busca">Voltar</Link></div>
    {erro&&<p role="alert" className="fleet-error">{erro}</p>}
    {carregando?<p>Carregando...</p>:(!editando||uid)&&<form className="fleet-panel fleet-form" onSubmit={salvar}>
      {campos.map(([k,label,tipo="text"])=><label key={k}>{label}<input type={tipo} step={tipo==="number"?"any":undefined} min={tipo==="number"?0:undefined} required={k==="Emp"||k==="Nr Pneu"} readOnly={editando&&(k==="Emp"||k==="Nr Pneu")} value={dados[k]??""} onChange={e=>setDados(v=>({...v,[k]:e.target.value}))}/></label>)}
      <p className="fleet-muted fleet-form-full">O DOT é texto para preservar zeros à esquerda. A empresa e o número de fogo identificam o registro e não podem ser alterados nesta tela.</p>
      <button disabled={salvando} className="fleet-action fleet-form-full">{salvando?"Salvando...":"Salvar cadastro"}</button>
    </form>}
  </div>;
}
