// Identidade confirmada pelo servidor, nunca por metadados locais.
export async function confirmarIdentidadeHomologacao(auth, sessao) {
  const id = sessao?.user?.id;
  const token = sessao?.access_token;
  if (typeof id !== "string" || !id.trim() || typeof token !== "string" || !token.trim()) return null;
  try {
    const resposta = await auth.getUser(token);
    const usuario = resposta?.data?.user;
    return !resposta?.error && usuario?.id === id && usuario.is_anonymous === false ? id : null;
  } catch {
    return null;
  }
}
