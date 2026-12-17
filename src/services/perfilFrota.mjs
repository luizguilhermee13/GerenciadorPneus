// Espelha os perfis legados das políticas atuais, sem substituir a autorização SQL.
export function perfilFrota(sessao) {
  const usuario = sessao?.user;
  if (!usuario?.id || usuario.is_anonymous === true) return null;
  const meta = usuario.app_metadata;
  if (meta?.frota_operador === true || meta?.frota_perfil === "operador") return "operador";
  if (meta?.frota_perfil === "consulta") return "consulta";
  return null;
}
