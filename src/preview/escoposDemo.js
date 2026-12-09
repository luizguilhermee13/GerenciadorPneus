// Simulador isolado da Etapa 6. Não usa o cliente real, storage ou rede.
import { podeConsultar } from "../services/escopos.js";

export const perfisDemo = Object.freeze(["administrador", "supervisor", "operador", "financeiro", "consulta"]);
const nomes = { administrador: "Administrador", supervisor: "Supervisor", operador: "Operador", financeiro: "Financeiro", consulta: "Consulta" };
export const nomePerfil = perfil => nomes[perfil] ?? "Sem perfil";
const vinculo = (empresa, garagem_id, perfil) => ({ empresa, garagem_id, perfil, revisao: 1 });
const dados = [
  { empresa: "027", garagem_id: 1, fogo: "00001", vida: "NOVO", posicao: "ESTOQUE", sulco: 14, situacao: "DISPONÍVEL" },
  { empresa: "027", garagem_id: 2, fogo: "00002", vida: "R1", posicao: "DE", sulco: 8, situacao: "MONTADO" },
  { empresa: "27", garagem_id: 1, fogo: "00001", vida: "R2", posicao: "ESTOQUE", sulco: 5, situacao: "PARA REFORMAR" },
];
const falha = () => ({ data: null, error: { code: "42501", message: "Acesso não autorizado." } });
const resposta = data => ({ data: structuredClone(data), error: null });

export function criarClienteEscoposDemo(perfil) {
  // A mesma identidade tem papéis diferentes por par. 027 e 27 são distintos.
  const vinculos = perfisDemo.includes(perfil)
    ? [vinculo("027", 1, perfil), vinculo("027", 2, perfil === "financeiro" ? "financeiro" : "consulta"), vinculo("27", 1, perfil === "administrador" ? "administrador" : "consulta")]
    : [];
  return {
    async rpc(nome, args = {}) {
      if (nome === "meus_vinculos_frota") return resposta(vinculos);
      const v = vinculos.find(v => v.empresa === args.p_empresa && v.garagem_id === args.p_garagem_id);
      if (!v) return falha();
      const paginar = linhas => linhas.slice(args.p_offset ?? 0, (args.p_offset ?? 0) + (args.p_limite ?? 20));
      const mesmoPar = r => r.empresa === v.empresa && r.garagem_id === v.garagem_id;
      if (nome === "relatorio_pneus_escopo" && podeConsultar(v, "operacao.ler")) {
        return resposta(paginar(dados.filter(mesmoPar).map(p => ({ ...p, uid: v.empresa + "-" + p.fogo }))));
      }
      if (nome === "resumo_financeiro_escopo" && podeConsultar(v, "financeiro.ler")) {
        return resposta(v.garagem_id === 1 ? { mes: 3500, aberto: 1200 } : { mes: 900, aberto: 300 });
      }
      if (nome === "listar_usuarios_frota_escopo" && podeConsultar(v, "acessos.ler")) {
        return resposta(paginar(perfisDemo.map((p, i) => ({ usuario: "DEMO-" + v.empresa + "-" + v.garagem_id + "-" + (i + 1), perfil: p, ativo: true, revisao: 1, habilitado: true }))));
      }
      if (nome === "consultar_auditoria_frota_escopo" && podeConsultar(v, "auditoria.ler")) {
        return resposta(paginar([{ chave: "demo-" + v.empresa + "-" + v.garagem_id, modulo: "acesso", acao: "atribuicao", empresa: v.empresa, garagem_id: v.garagem_id, ocorrido_em: "2026-12-01T12:00:00Z", responsavel: "Administrador fictício", origem_responsavel: "usuario" }]));
      }
      return falha();
    },
  };
}
