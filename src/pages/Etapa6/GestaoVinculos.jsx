import { useRef, useState } from "react";
import { alterarVinculoEscopo, perfisEditaveis, podeEditarVinculo } from "../../services/escopos.js";
import { nomePerfil, identidadesDemo, nomeIdentidade, usuarioDemo } from "../../preview/escoposDemo.js";

function nomeUsuario(id) {
  const identidade = identidadesDemo.find(p => usuarioDemo(p) === id);
  if (identidade) return nomeIdentidade(identidade) + " demo";
  return id.endsWith("000006") ? "Conta habilitada sem perfil" : id.endsWith("000007") ? "Operador legado" : id;
}

function Editor({ cliente, chave, alvo, fechar, concluir }) {
  const [perfil, setPerfil] = useState(alvo.perfil ?? "consulta");
  const [ativo, setAtivo] = useState(alvo.revisao === 0 || alvo.ativo);
  const [motivo, setMotivo] = useState("");
  const [erro, setErro] = useState("");
  const [enviando, setEnviando] = useState(false);
  const trava = useRef(false);
  const pedidoAnterior = useRef(null);
  const alterado = perfil !== alvo.perfil || ativo !== alvo.ativo;
  async function salvar(e) {
    e.preventDefault();
    if (trava.current || !alterado) return;
    trava.current = true;
    setEnviando(true);
    setErro("");
    const campos = { usuario: alvo.usuario, perfil, ativo, revisao: alvo.revisao, motivo: motivo.trim() };
    const assinatura = JSON.stringify(campos);
    const id = pedidoAnterior.current?.assinatura === assinatura ? pedidoAnterior.current.id : crypto.randomUUID();
    pedidoAnterior.current = { assinatura, id };
    try {
      await alterarVinculoEscopo(cliente, chave, { id, ...campos });
      concluir();
    } catch (e) {
      setErro(e.message);
    } finally {
      trava.current = false;
      setEnviando(false);
    }
  }
  return <form onSubmit={salvar} className="fleet-panel fleet-form stock-offset">
    <h2 className="fleet-form-full">Editar vínculo: {nomeUsuario(alvo.usuario)}</h2>
    <p className="fleet-muted fleet-form-full">Empresa e garagem selecionadas. Revisão {alvo.revisao}. A alteração afeta somente este par.</p>
    {erro && <p role="alert" className="fleet-error fleet-form-full">{erro}</p>}
    <label>Perfil
      <select value={perfil} disabled={enviando || !alvo.habilitado} onChange={e => setPerfil(e.target.value)}>
        {perfisEditaveis.map(p => <option key={p} value={p}>{nomePerfil(p)}</option>)}
      </select>
    </label>
    <label>Vínculo
      <select value={String(ativo)} disabled={enviando || alvo.revisao === 0} onChange={e => setAtivo(e.target.value === "true")}>
        <option value="true" disabled={!alvo.habilitado}>Ativo</option>
        <option value="false">Inativo (revogar)</option>
      </select>
    </label>
    {!alvo.habilitado && <p className="fleet-warning fleet-form-full">Conta legada sem habilitação: somente revogação do perfil atual é permitida.</p>}
    <label className="fleet-form-full">Motivo da alteração
      <input required maxLength={500} value={motivo} disabled={enviando} onChange={e => setMotivo(e.target.value)} />
    </label>
    <div className="fleet-form-full stock-actions">
      <button className="fleet-action" disabled={enviando || !alterado || !motivo.trim() || (!alvo.habilitado && ativo)}>{enviando ? "Salvando…" : "Confirmar alteração"}</button>
      <button type="button" className="fleet-secondary" disabled={enviando} onClick={fechar}>Cancelar</button>
    </div>
  </form>;
}
export default function GestaoVinculos({ cliente, chave, data, identidade, atualizar }) {
  const [alvo, setAlvo] = useState(null);
  const eu = usuarioDemo(identidade);
  return <>
    <div className="fleet-toolbar"><p className="fleet-muted">Contas e vínculos do escopo. Ações administrativas somente sobre contas não administrativas.</p>
      <button type="button" className="fleet-secondary" onClick={atualizar} disabled={!!alvo}>Recarregar lista</button>
    </div>
    <div className="fleet-scroll stock-offset"><table className="fleet-table">
      <thead><tr>{["Usuário fictício","Perfil","Vínculo","Habilitação","Revisão","Ações"].map(c => <th scope="col" key={c}>{c}</th>)}</tr></thead>
      <tbody>{data.map(u => <tr key={u.usuario}>
        <td>{nomeUsuario(u.usuario)}{u.usuario === eu ? " (você)" : ""}</td><td>{nomePerfil(u.perfil)}</td>
        <td>{u.revisao === 0 ? "Sem vínculo" : u.ativo ? "Ativo" : "Inativo"}</td><td>{u.habilitado ? "Sim" : "Não"}</td><td>{u.revisao}</td>
        <td>{podeEditarVinculo(eu,u) ? <button type="button" className="fleet-secondary" disabled={!!alvo} onClick={() => setAlvo(u)}>{u.revisao === 0 ? "Atribuir perfil" : "Editar vínculo"}</button> : "Protegido"}</td>
      </tr>)}</tbody>
    </table></div>
    {!data.length && <p className="fleet-muted">Nenhum vínculo disponível.</p>}
    {alvo && <Editor key={alvo.usuario} cliente={cliente} chave={chave} alvo={alvo} fechar={() => setAlvo(null)} concluir={() => { setAlvo(null); atualizar(true); }} />}
  </>;
}
