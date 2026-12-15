import { supabase } from "./supabaseClient";
import { textoSeguro } from "./valores.js";
export { hoje, brl, centavos, centavosItem, moeda } from "./valores.js";
export async function obter(query) {
  const {data,error}=await query;
  if(error)throw error;
  return data;
}
export async function todas(tabela,campos="*",filtrar=q=>q,chave="id") {
  const dados=[];
  for(;;){
    let q=filtrar(supabase.from(tabela).select(campos)).order(chave).limit(500);
    if(dados.length)q=q.gt(chave,dados.at(-1)[chave]);
    const lote=await obter(q);
    if(!lote?.length)return dados;
    dados.push(...lote);
  }
}
export function aviso(e){
 if(e?.code==="42501")return "Seu perfil não tem permissão para esta operação.";
 if(e?.code==="23505")return "Registro duplicado. Confira as notas e pagamentos já registrados antes de reenviar.";
 if(/fetch|network/i.test(e?.message??""))return "Falha de conexão. Confira o histórico antes de reenviar.";
 return e?.message||"Não foi possível concluir.";
}

export function exportar(nome,formato,linhas){
 if(formato!=="csv")throw new Error("Formato indisponível.");
 const csv=linhas.map(l=>l.map(v=>'"'+String(textoSeguro(v)??"").replaceAll('"','""')+'"').join(";")).join("\r\n");
 const url=URL.createObjectURL(new Blob(["\ufeff"+csv],{type:"text/csv;charset=utf-8"}));
 const a=document.createElement("a");a.href=url;a.download=nome+".csv";a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
}
