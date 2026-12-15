import { useRef, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { supabase } from "../../services/supabaseClient";
import { montarRegistroFrota, salvarRegistroFrota } from "../../services/registrosFrota.js";

export default function RegistrarFrota({ tipo }) {
  const calibragem = tipo === "calibragem";
  const destino = calibragem ? "/calibragem/registros" : "/controle-km";
  const navigate = useNavigate();
  const bloqueio = useRef(false);
  const pedido = useRef(null);
  const [salvando,setSalvando] = useState(false);
  const [erro,setErro] = useState("");
  async function salvar(e) {
    e.preventDefault();
    if (bloqueio.current) return;
    bloqueio.current = true;
    setErro(""); setSalvando(true);
    try {
      const registro = montarRegistroFrota(tipo,Object.fromEntries(new FormData(e.currentTarget)));
      const assinatura = JSON.stringify(registro);
      if (pedido.current && pedido.current.assinatura !== assinatura)
        throw new Error("Há um envio anterior sem confirmação. Confira o histórico antes de alterar os dados.");
      if (!pedido.current) pedido.current = { assinatura, id: crypto.randomUUID() };
      await salvarRegistroFrota(supabase,pedido.current.id,registro);
      pedido.current = null;
      navigate(destino,{replace:true,state:{mensagem:"Registro salvo com sucesso."}});
    } catch (e) {
      setErro(e.message || "Não foi possível confirmar o registro. Confira o histórico antes de reenviar.");
    } finally { bloqueio.current = false; setSalvando(false); }
  }
  return <div className="fleet-dashboard">
    <div className="fleet-toolbar"><h1>{calibragem?"Registrar calibragem":"Registrar quilometragem"}</h1><Link className="fleet-secondary" to={destino}>Ver registros</Link></div>
    <p className="fleet-muted">{calibragem?"Informe a empresa e o número de fogo exatamente como cadastrados. A pressão é registrada no histórico operacional; não altera a posição do pneu.":"Informe o número do veículo exatamente como cadastrado. O banco rejeita leituras inferiores às anteriores."}</p>
    {erro && <p role="alert" className="fleet-error">{erro}</p>}
    <form className="fleet-panel fleet-form" onSubmit={salvar}>
      {calibragem ? <>
        <label>Empresa<input name="empresa" required disabled={salvando}/></label>
        <label>Número de fogo<input name="numero_fogo" required disabled={salvando}/></label>
        <label>Pressão medida<input name="pressao" type="number" step="any" min="0.000001" required disabled={salvando}/></label>
      </> : <>
        <label>Número do veículo<input name="carro" required disabled={salvando}/></label>
        <label>Odômetro (km)<input name="odometro" type="number" min="0" step="1" required disabled={salvando}/></label>
      </>}
      <label className="fleet-form-full">Observação<textarea name="observacao" maxLength={500} disabled={salvando}/></label>
      <button className="fleet-action fleet-form-full" disabled={salvando}>{salvando?"Salvando…":"Salvar registro"}</button>
    </form>
  </div>;
}
