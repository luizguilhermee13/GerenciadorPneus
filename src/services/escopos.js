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
