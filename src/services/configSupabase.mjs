// Validação de configuração do cliente, sem consultar o banco.
// A leitura do JWT serve apenas para identificar o tipo de chave, não para autenticá-lo.
export function validarConfigSupabase({ VITE_SUPABASE_URL: url, VITE_SUPABASE_ANON_KEY: chave } = {}) {
  const falha = () => { throw new Error("Configuração Supabase inválida: informe URL HTTPS e chave pública anon/publishable compatíveis."); };
  if (typeof url !== "string" || typeof chave !== "string" || !url || !chave || url !== url.trim() || chave !== chave.trim()) falha();
  let destino;
  try { destino = new URL(url); } catch { falha(); }
  const local = destino.protocol === "http:" && ["localhost", "127.0.0.1", "[::1]"].includes(destino.hostname);
  if ((!local && destino.protocol !== "https:") || destino.username || destino.password || destino.search || destino.hash || !["", "/"].includes(destino.pathname)) falha();
  if (/^sb_publishable_[A-Za-z0-9_-]+$/.test(chave)) return { url, chave };
  if (!/^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(chave)) falha();
  let claims;
  try { claims = JSON.parse(atob(chave.split(".")[1].replace(/-/g, "+").replace(/_/g, "/"))); } catch { falha(); }
  if (claims?.role !== "anon") falha();
  const ref = /^([a-z0-9]+)\.supabase\.co$/.exec(destino.hostname)?.[1];
  if (ref && claims.ref !== ref) falha();
  return { url, chave };
}
