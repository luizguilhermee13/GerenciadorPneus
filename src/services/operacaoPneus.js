import { supabase } from "./supabaseClient";

export const posicoes = ["DD", "DE", "TDE", "TDI", "TEE", "TEI"];
export const tipos = {
  instalacao: "Instalação",
  retirada: "Retirada",
  sulco: "Sulco",
  calibragem: "Calibragem",
  core: "Classificação CORE",
};

export async function consultar(query) {
  const { data, error, count } = await query;
  if (error) throw error;
  return { data, count };
}

export function mensagemOperacao(error) {
  if (error.code === "23505") return "O pneu já está instalado ou a posição está ocupada.";
  if (error.code === "42501") return "Seu perfil não tem permissão para a operação.";
  if (["42P01", "PGRST202", "PGRST205"].includes(error.code)) return "A operação precisa da migração da Etapa 2.";
  if (/fetch|network/i.test(error.message)) return "Falha de conexão com o Supabase.";
  return error.message || "Não foi possível concluir a operação.";
}

export function montarDados(tipo, form) {
  switch (tipo) {
    case "retirada": return { destino: form.get("destino"), garagem: form.get("garagem").trim() };
    case "calibragem": return { antes: Number(form.get("antes")), depois: Number(form.get("depois")) };
    case "sulco": return { mm: Number(form.get("mm")), ...(form.get("km") ? { km: Number(form.get("km")) } : {}) };
    case "core": return { core: form.get("core") === "sim" };
    default: return {};
  }
}

export function registrarOperacao(params) {
  return consultar(supabase.rpc("registrar_operacao_pneu", params));
}
