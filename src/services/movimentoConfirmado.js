export const posicoes=["DD","DE","TDE","TDI","TEE","TEI"];
export const tipos={confirmacao:"Confirmar montagem existente",instalacao:"Instalar do estoque",retirada:"Retirar para estoque",sulco:"Medir sulco"};
export function montarMovimento(pneu,form){
 const p_empresa=String(pneu?.Emp??"").trim(),p_fogo=String(pneu?.["Nr Pneu"]??"").trim();
 const p_tipo=String(form.tipo??""),p_carro=String(form.carro??""),p_posicao=String(form.posicao??""),p_observacao=String(form.observacao??"").trim();
 if(!p_empresa||!p_fogo||!Object.hasOwn(tipos,p_tipo)||!p_carro||!posicoes.includes(p_posicao)||!p_observacao||p_observacao.length>500||form.confirmado!==true)throw Error("Confira a identidade, veículo, posição e confirmação física. A observação é obrigatória.");
 let p_garagem=null,p_mm=null;
 if(p_tipo==="retirada"){
  if(!/^\d+$/.test(String(form.garagem??""))||!Number.isSafeInteger(Number(form.garagem))||Number(form.garagem)<=0)throw Error("Selecione uma garagem de destino.");
  p_garagem=Number(form.garagem);
 }
 if(p_tipo==="sulco"){
  const mm=String(form.mm??"").trim();
  if(!/^\d+(?:\.\d{1,3})?$/.test(mm)||!Number.isFinite(Number(mm)))throw Error("Informe sulco não negativo com até três casas decimais.");
  p_mm=Number(mm);
 }
 return {p_empresa,p_fogo,p_tipo,p_carro,p_posicao,p_garagem,p_mm,p_observacao,p_confirmado:true};
}
