// Configuração exclusiva para o candidato de homologação. Sem fallback.
const producao="ghbbleysmtkwuwuoiexq";
export function validarConfigHomologacao({ref,url,chave,autorizada,vercel=false}={}){
 if(vercel)throw Error("Build de homologação não permitido na Vercel atual.");
 if(autorizada!=="sim")throw Error("Configuração explícita de homologação obrigatória.");
 if(typeof ref!=="string"||!/^[a-z0-9]{20}$/.test(ref)||ref===producao)throw Error("Referência de homologação inválida ou produtiva.");
 if(url!=="https://"+ref+".supabase.co")throw Error("URL não corresponde à referência de homologação.");
 if(typeof chave!=="string"||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(chave))throw Error("Use somente uma chave publishable de homologação.");
 return Object.freeze({ref,url,chave});
}
