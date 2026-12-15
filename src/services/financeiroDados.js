import { supabase } from "./supabaseClient";
export { hoje, brl, centavos, centavosItem, moeda } from "./valores.js";
export async function obter(query) {
  const {data,error}=await query;
  if(error)throw error;
  return data;
}
export async function todas(tabela,campos="*",filtrar=q=>q) {
  const dados=[];
  for(;;){
    let q=filtrar(supabase.from(tabela).select(campos)).order("id").limit(500);
    if(dados.length)q=q.gt("id",dados.at(-1).id);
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
