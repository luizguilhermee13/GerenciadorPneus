export function identidadePneu(empresa,fogo) {
  const e=String(empresa??"").trim(), f=String(fogo??"").trim();
  if(!e||!f)throw new Error("Informe empresa e número de fogo.");
  return {empresa:e,fogo:f};
}
export function textoAnalise(valor) {
  const texto=String(valor??"").trim();
  if(!texto||texto.length>500)throw new Error("Informe um motivo ou justificativa de até 500 caracteres.");
  return texto;
}
export function motivoBloqueio(pneu,abertas,ambiguas) {
  if(!pneu)return "Pneu não encontrado.";
  if(String(pneu.status_pneu??"").trim().toUpperCase()==="SUCATA")return "Pneu já cadastrado como sucata.";
  if(String(pneu.posicao??"").trim().toUpperCase()!=="ESTOQUE")return "Posição de estoque não confirmada.";
  if(abertas>0||ambiguas>0)return "Coleta em aberto ou possível vínculo histórico pendente.";
  return "";
}
