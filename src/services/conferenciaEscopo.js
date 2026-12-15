export function montarConferencia(escopo, fisico, observacao) {
  if (!escopo?.empresa || !escopo?.medida) throw new Error("Selecione um escopo.");
  const texto=String(fisico??"").trim(), n=Number(texto), sistema=Number(escopo.sistema);
  const nota=String(observacao??"").trim();
  if (!/^\d+$/.test(texto)||!Number.isSafeInteger(n)||n>2147483647) throw new Error("Informe a contagem física inteira e não negativa.");
  if (!Number.isInteger(sistema)||sistema<=0||sistema>2147483647) throw new Error("Atualize o saldo.");
  if (nota.length>1000 || (n!==sistema&&!nota)) throw new Error("Justifique a diferença em até 1000 caracteres.");
  return {empresa:escopo.empresa,garagem:escopo.garagem??null,medida:escopo.medida,sistema,fisico:n,observacao:nota};
}
export async function salvarConferencia(cliente,id,registro) {
  const tabela="estoque_conferencias_escopo";
  const {data,error}=await cliente.from(tabela).insert({id,...registro}).select("id").single();
  if(!error&&data?.id===id)return id;
  // Antes de repetir, conferir a gravação anterior, inclusive quando o saldo mudou.
  const {data:anterior,error:consulta}=await cliente.from(tabela).select("*").eq("id",id).maybeSingle();
  if(!consulta&&anterior&&Object.entries({id,...registro}).every(([k,v])=>anterior[k]===v))return id;
  throw error||new Error("Não foi possível confirmar a conferência.");
}
