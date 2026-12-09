// Simulador isolado da Etapa 6. Não usa o cliente real, storage ou rede.
import { podeConsultar, perfisEditaveis, validarAlteracaoVinculo } from "../services/escopos.js";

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

// As identidades são estáveis entre escopos; papel não é a identidade.
export const usuarioDemo = perfil => "00000000-0000-4000-8000-" + String(perfisDemo.indexOf(perfil) + 1).padStart(12, "0");
const pares = [["027", 1], ["027", 2], ["27", 1]];
export function criarAmbienteEscoposDemo() {
  const linhas = pares.flatMap(([empresa, garagem_id]) => [
    ...perfisDemo.map(p => ({
      empresa, garagem_id, usuario: usuarioDemo(p),
      perfil: empresa === "027" && garagem_id === 1 ? p
        : p === "financeiro" && empresa === "027" ? "financeiro"
        : p === "administrador" && empresa === "27" ? "administrador" : "consulta",
      ativo: true, revisao: 1, habilitado: true,
    })),
    { empresa, garagem_id, usuario: "00000000-0000-4000-8000-000000000006", perfil: null, ativo: false, revisao: 0, habilitado: true },
    { empresa, garagem_id, usuario: "00000000-0000-4000-8000-000000000007", perfil: "operador", ativo: true, revisao: 1, habilitado: false },
  ]);
  const registros = new Map();
  const eventos = pares.map(([empresa, garagem_id]) => ({
    chave: "demo-" + empresa + "-" + garagem_id, modulo: "acesso", acao: "atribuicao",
    empresa, garagem_id, ocorrido_em: "2026-12-01T12:00:00Z", responsavel: usuarioDemo("administrador"), origem_responsavel: "usuario",
  }));
  return {
    criarCliente(identidade) {
      const usuario = perfisDemo.includes(identidade) ? usuarioDemo(identidade) : null;
      return {
        async rpc(nome, args = {}) {
          const vinculos = linhas.filter(r => r.usuario === usuario && r.ativo && r.revisao > 0)
            .map(r => ({ ...vinculo(r.empresa, r.garagem_id, r.perfil), revisao: r.revisao }));
          if (nome === "meus_vinculos_frota") return resposta(vinculos);
          const v = vinculos.find(v => v.empresa === args.p_empresa && v.garagem_id === args.p_garagem_id);
          if (!v) return falha();
          const paginar = itens => itens.slice(args.p_offset ?? 0, (args.p_offset ?? 0) + (args.p_limite ?? 20));
          const mesmoPar = r => r.empresa === v.empresa && r.garagem_id === v.garagem_id;
          if (nome === "relatorio_pneus_escopo" && podeConsultar(v, "operacao.ler")) {
            return resposta(paginar(dados.filter(mesmoPar).map(p => ({ ...p, uid: v.empresa + "-" + p.fogo }))));
          }
          if (nome === "resumo_financeiro_escopo" && podeConsultar(v, "financeiro.ler")) {
            return resposta(v.garagem_id === 1 ? { mes: 3500, aberto: 1200 } : { mes: 900, aberto: 300 });
          }
          if (nome === "listar_usuarios_frota_escopo" && podeConsultar(v, "acessos.ler")) {
            return resposta(paginar(linhas.filter(mesmoPar).map(({ usuario, perfil, ativo, revisao, habilitado }) => ({ usuario, perfil, ativo, revisao, habilitado }))));
          }
          if (nome === "consultar_auditoria_frota_escopo" && podeConsultar(v, "auditoria.ler")) {
            return resposta(paginar(eventos.filter(mesmoPar).sort((a,b) => b.ocorrido_em.localeCompare(a.ocorrido_em) || a.chave.localeCompare(b.chave))));
          }
          if (nome === "alterar_vinculo_frota_escopo" && podeConsultar(v, "acessos.alterar")) {
            const invalido = () => ({ data: null, error: { code: "22023", message: "Vínculo inválido ou desatualizado." } });
            let p;
            try {
              p = validarAlteracaoVinculo({ id: args.p_id, usuario: args.p_usuario, perfil: args.p_perfil, ativo: args.p_ativo, revisao: args.p_revisao, motivo: args.p_motivo });
            } catch { return invalido(); }
            if (p.usuario === usuario) return falha();
            const assinatura = JSON.stringify([usuario,v.empresa,v.garagem_id,p]);
            const anterior = registros.get(p.id);
            if (anterior) return anterior.assinatura === assinatura ? resposta(anterior.revisao) : falha();
            const alvo = linhas.find(r => mesmoPar(r) && r.usuario === p.usuario);
            if (!alvo || alvo.perfil === "administrador" || !perfisEditaveis.includes(p.perfil)) return falha();
            if (!alvo.habilitado && (alvo.revisao === 0 || p.ativo || p.perfil !== alvo.perfil)) return falha();
            if (alvo.revisao !== p.revisao || (alvo.perfil === p.perfil && alvo.ativo === p.ativo)) return invalido();
            const acao = alvo.revisao === 0 ? "atribuicao" : !p.ativo ? "revogacao" : "alteracao";
            Object.assign(alvo, { perfil: p.perfil, ativo: p.ativo, revisao: alvo.revisao + 1 });
            registros.set(p.id, { assinatura, revisao: alvo.revisao });
            eventos.push({ chave: "acesso:" + p.id, modulo: "acesso", acao, empresa: v.empresa,
              garagem_id: v.garagem_id, ocorrido_em: new Date().toISOString(), responsavel: usuario, origem_responsavel: "usuario" });
            return resposta(alvo.revisao);
          }
          return falha();
        },
      };
    },
  };
}
export function criarClienteEscoposDemo(perfil) {
  return criarAmbienteEscoposDemo().criarCliente(perfil);
}
