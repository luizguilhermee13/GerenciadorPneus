// Compatibilidade com as políticas vigentes (etapas 1–5).
// Use somente app_metadata de uma sessão autenticada, nunca user_metadata.
// O marcador booleano legado ainda prevalece no banco; não o altere
// isoladamente no frontend.
export function perfilLegado(sessao) {
  const meta = sessao?.user?.app_metadata;
  if (meta?.frota_operador === true || meta?.frota_perfil === "operador") return "operador";
  if (meta?.frota_perfil === "consulta") return "consulta";
  return null;
}

// Proposta da Etapa 6, separada da autorização atualmente em uso.
// Não concede acesso real e não substitui RLS nem as verificações nas RPCs.
const leitura = ["operacao.ler", "operacao.exportar"];
const operacao = [...leitura, "operacao.registrar", "sucata.solicitar", "estoque.solicitar_ajuste"];
const financeiro = ["financeiro.ler", "financeiro.exportar", "financeiro.registrar"];
export const permissoesPropostas = Object.freeze({
  administrador: Object.freeze(["acessos.ler", "acessos.alterar", "auditoria.ler"]),
  supervisor: Object.freeze([...leitura, "sucata.aprovar", "estoque.aprovar_ajuste", "operacao.aprovar_correcao"]),
  operador: Object.freeze(operacao),
  financeiro: Object.freeze(financeiro),
  consulta: Object.freeze(leitura),
});

const acoesAprovacao = new Set(["sucata.aprovar", "estoque.aprovar_ajuste", "operacao.aprovar_correcao"]);
const textoValido = valor => typeof valor === "string" && valor.length > 0 && valor.trim() === valor;

// Avalia uma ação em um único par empresa/garagem confirmado.
// Não converte códigos para número, não aceita curingas e não cruza
// empresas e garagens de vínculos diferentes. Dados desconhecidos são negados.
// Para uso real, identidade, vínculos, solicitante e alvo devem vir do servidor.
export function avaliarPermissaoProposta({ usuario, perfil, vinculos, acao, empresa, garagem, solicitante, alvo } = {}) {
  if (!textoValido(usuario) || !textoValido(empresa) || !textoValido(garagem)) return false;
  if (empresa === "*" || garagem === "*") return false;
  if (!Object.hasOwn(permissoesPropostas, perfil) || !permissoesPropostas[perfil].includes(acao)) return false;
  if (!Array.isArray(vinculos) || !vinculos.some(v =>
    v?.confirmado === true && v.empresa === empresa && v.garagem === garagem
  )) return false;
  if (acoesAprovacao.has(acao) && (!textoValido(solicitante) || solicitante === usuario)) return false;
  if (acao === "acessos.alterar" && (!textoValido(alvo) || alvo === usuario)) return false;
  return true;
}
