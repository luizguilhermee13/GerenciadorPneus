import { permissoesPropostas } from "./permissoes.js";

// O servidor fornece os vínculos. Não combina perfil de um vínculo com outro.
// Nenhum fallback para claims legados ou para empresa/garagem padrão.
export const chaveEscopo = ({ empresa, garagem_id }) => JSON.stringify([empresa, garagem_id]);
export function validarVinculos(linhas) {
  if (!Array.isArray(linhas)) throw Error("Resposta de vínculos inválida.");
  const vistos = new Set();
  return linhas.map(linha => {
    const { empresa, garagem_id, perfil, revisao } = linha ?? {};
    if (typeof empresa !== "string" || !empresa || empresa.trim() !== empresa || empresa === "*"
      || !Number.isSafeInteger(garagem_id) || garagem_id <= 0
      || !Object.hasOwn(permissoesPropostas, perfil) || !Number.isSafeInteger(revisao) || revisao <= 0) {
      throw Error("Vínculo inválido.");
    }
    const vinculo = { empresa, garagem_id, perfil, revisao };
    const chave = chaveEscopo(vinculo);
    if (vistos.has(chave)) throw Error("Vínculo duplicado.");
    vistos.add(chave);
    return Object.freeze(vinculo);
  });
}

export function escopoSelecionado(vinculos, chave) {
  return vinculos.find(v => chaveEscopo(v) === chave) ?? null;
}
export function podeConsultar(vinculo, acao) {
  return !!vinculo && Object.hasOwn(permissoesPropostas, vinculo.perfil)
    && permissoesPropostas[vinculo.perfil].includes(acao);
}
const consultas = Object.freeze({
  pneus: { acao: "operacao.ler", rpc: "relatorio_pneus_escopo", paginado: true },
  financeiro: { acao: "financeiro.ler", rpc: "resumo_financeiro_escopo" },
  usuarios: { acao: "acessos.ler", rpc: "listar_usuarios_frota_escopo", paginado: true },
  auditoria: { acao: "auditoria.ler", rpc: "consultar_auditoria_frota_escopo", paginado: true },
});

async function executar(cliente, nome, args) {
  const { data, error } = await cliente.rpc(nome, args);
  if (error) throw Error("Não foi possível consultar os dados autorizados.");
  return data;
}
export async function obterVinculos(cliente) {
  return validarVinculos(await executar(cliente, "meus_vinculos_frota", {}));
}

// Revalida os vínculos antes de cada consulta. O backend continua responsável
// por RLS e autorização; este adaptador é apenas a proteção de interface.
export async function consultarEscopo(cliente, chave, modulo, offset = 0) {
  if (!Object.hasOwn(consultas, modulo)) throw Error("Módulo indisponível.");
  if (!Number.isSafeInteger(offset) || offset < 0) throw Error("Página inválida.");
  const config = consultas[modulo];
  const vinculo = escopoSelecionado(await obterVinculos(cliente), chave);
  if (!podeConsultar(vinculo, config.acao)) throw Error("Acesso não autorizado.");
  const args = { p_empresa: vinculo.empresa, p_garagem_id: vinculo.garagem_id };
  if (config.paginado) Object.assign(args, { p_limite: 20, p_offset: offset });
  const data = await executar(cliente, config.rpc, args);
  if (config.paginado ? !Array.isArray(data) : !data || typeof data !== "object" || Array.isArray(data)) {
    throw Error("Resposta de consulta indisponível.");
  }
  return data;
}

export const perfisEditaveis = Object.freeze(["supervisor", "operador", "financeiro", "consulta"]);
export function podeEditarVinculo(usuarioAtual, alvo) {
  return typeof usuarioAtual === "string" && !!usuarioAtual && !!alvo
    && alvo.usuario !== usuarioAtual && alvo.perfil !== "administrador"
    && (alvo.habilitado === true || (alvo.ativo === true && perfisEditaveis.includes(alvo.perfil)));
}
export function validarAlteracaoVinculo({ id, usuario, perfil, ativo, revisao, motivo } = {}) {
  if (typeof id !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)
    || typeof usuario !== "string" || !usuario || !perfisEditaveis.includes(perfil)
    || typeof ativo !== "boolean" || !Number.isSafeInteger(revisao) || revisao < 0
    || (revisao === 0 && !ativo) || typeof motivo !== "string" || !motivo.trim() || motivo.trim().length > 500)
    throw Error("Informe perfil, status e motivo válidos.");
  return { id, usuario, perfil, ativo, revisao, motivo: motivo.trim() };
}

// A RPC continua sendo a autoridade, inclusive para revisão, alvo e idempotência.
export async function alterarVinculoEscopo(cliente, chave, pedido) {
  const p = validarAlteracaoVinculo(pedido);
  const vinculo = escopoSelecionado(await obterVinculos(cliente), chave);
  if (!podeConsultar(vinculo, "acessos.alterar")) throw Error("Acesso não autorizado.");
  const { data, error } = await cliente.rpc("alterar_vinculo_frota_escopo", {
    p_id: p.id, p_empresa: vinculo.empresa, p_garagem_id: vinculo.garagem_id,
    p_usuario: p.usuario, p_perfil: p.perfil, p_ativo: p.ativo, p_revisao: p.revisao, p_motivo: p.motivo,
  });
  if (error) throw Error(error.code === "22023"
    ? "Alteração inválida ou vínculo desatualizado. Recarregue a lista."
    : "Não foi possível confirmar a alteração autorizada.");
  if (!Number.isSafeInteger(data) || data !== p.revisao + 1) throw Error("Resposta inesperada. Recarregue a lista.");
  return data;
}
