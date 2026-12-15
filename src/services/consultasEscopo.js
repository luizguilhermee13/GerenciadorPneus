// Paginação explícita, sem fallback fictício.
export function validarPagina(limite,offsets){
  if(!Number.isSafeInteger(limite)||limite<1||limite>200||!offsets.every(n=>Number.isSafeInteger(n)&&n>=0&&n<=2147483647))throw Error("Página inválida.");
}
export async function consultarPagina(cliente,nome,args,limite,offset,{validarPar=true}={}){
  const {data,error}=await cliente.rpc(nome,{...args,p_limite:limite,p_offset:offset});
  if(error||!Array.isArray(data)||data.length>limite||data.some(r=>!r||typeof r!=="object"||
    (validarPar&&(r.empresa!==args.p_empresa||r.garagem_id!==args.p_garagem_id))))throw Error("Consulta indisponível ou resposta inválida.");
  return data;
}
