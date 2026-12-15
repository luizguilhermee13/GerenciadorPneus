// Simulador isolado da Etapa 6. Não usa o cliente real, storage ou rede.
import { podeConsultar, perfisEditaveis, validarAlteracaoVinculo } from "../services/escopos.js";
import { acoesFicha, validarDecisaoSucata } from "../services/sucatasEscopo.js";
import { criarCorrecoesDemo } from "./correcoesDemo.js";
import { criarAjustesDemo } from "./ajustesDemo.js";
import { criarEstornosDemo } from "./estornosDemo.js";

export const perfisDemo = Object.freeze(["administrador", "supervisor", "operador", "financeiro", "consulta"]);
export const identidadesDemo = Object.freeze([...perfisDemo,"financeiro2"]);
const nomes = { administrador: "Administrador", supervisor: "Supervisor", operador: "Operador", financeiro: "Financeiro", consulta: "Consulta" };
export const nomePerfil = perfil => nomes[perfil] ?? "Sem perfil";
export const nomeIdentidade = identidade => identidade==="financeiro2" ? "Financeiro 2" : nomePerfil(identidade);
const vinculo = (empresa, garagem_id, perfil) => ({ empresa, garagem_id, perfil, revisao: 1 });
const dados = [
  { empresa: "027", garagem_id: 1, fogo: "00001", vida: "NOVO", posicao: "ESTOQUE", sulco: 14, situacao: "DISPONÍVEL" },
  { empresa: "027", garagem_id: 1, fogo: "00003", vida: "R1", posicao: "DD", sulco: 8, situacao: "MONTADO" },
  { empresa: "027", garagem_id: 1, fogo: "00004", vida: "R2", posicao: "DE", sulco: 6, situacao: "MONTADO" },
  { empresa: "027", garagem_id: 1, fogo: "00005", vida: "NOVO", posicao: null, localizacao: "PRATELEIRA A", medida: "275/80R22,5", sulco: 14, situacao: "DISPONÍVEL" },
  { empresa: "027", garagem_id: 1, fogo: "00006", vida: "NOVO", posicao: null, localizacao: "PRATELEIRA A", medida: "275/80R22,5", sulco: 14, situacao: "DISPONÍVEL" },
  { empresa: "027", garagem_id: 2, fogo: "00002", vida: "R1", posicao: "DE", sulco: 8, situacao: "MONTADO" },
  { empresa: "27", garagem_id: 1, fogo: "00001", vida: "R2", posicao: "ESTOQUE", sulco: 5, situacao: "PARA REFORMAR" },
];
const falha = () => ({ data: null, error: { code: "42501", message: "Acesso não autorizado." } });
const resposta = data => ({ data: structuredClone(data), error: null });

// As identidades são estáveis entre escopos; papel não é a identidade.
export const usuarioDemo = perfil => "00000000-0000-4000-8000-" + String(perfil==="financeiro2"?8:perfisDemo.indexOf(perfil) + 1).padStart(12, "0");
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
    { empresa, garagem_id, usuario: usuarioDemo("financeiro2"), perfil: empresa==="027"?"financeiro":"consulta", ativo: true, revisao: 1, habilitado: true },
    { empresa, garagem_id, usuario: "00000000-0000-4000-8000-000000000006", perfil: null, ativo: false, revisao: 0, habilitado: true },
    { empresa, garagem_id, usuario: "00000000-0000-4000-8000-000000000007", perfil: "operador", ativo: true, revisao: 1, habilitado: false },
  ]);
  const pneus = structuredClone(dados);
  const fichas = [];
  const gravacoesSucata = new Map();
  const motivosSucata = [{codigo:"DEMO-CORTE",descricao:"Corte na lateral"},{codigo:"DEMO-DESGASTE",descricao:"Desgaste excessivo"}];
  const registros = new Map();
  const eventos = pares.map(([empresa, garagem_id]) => ({
    chave: "demo-" + empresa + "-" + garagem_id, modulo: "acesso", acao: "atribuicao",
    empresa, garagem_id, ocorrido_em: "2026-12-01T12:00:00Z", responsavel: usuarioDemo("administrador"), origem_responsavel: "usuario",
  }));
  const rpcCorrecoes = criarCorrecoesDemo(pneus,eventos);
  const ajustesDemo = criarAjustesDemo(pneus,eventos,fichas);
  const rpcEstornos = criarEstornosDemo(eventos,usuarioDemo("financeiro"));
  return {
    criarCliente(identidade) {
      const usuario = identidadesDemo.includes(identidade) ? usuarioDemo(identidade) : null;
      return {
        async rpc(nome, args = {}) {
          const vinculos = linhas.filter(r => r.usuario === usuario && r.ativo && r.revisao > 0)
            .map(r => ({ ...vinculo(r.empresa, r.garagem_id, r.perfil), revisao: r.revisao }));
          if (nome === "meus_vinculos_frota") return resposta(vinculos);
          const v = vinculos.find(v => v.empresa === args.p_empresa && v.garagem_id === args.p_garagem_id);
          if (!v) return falha();
          const estorno = rpcEstornos(nome,args,v,usuario);
          if (estorno !== undefined) return estorno;
          const correcao = rpcCorrecoes(nome,args,v,usuario);
          if (correcao !== undefined) return correcao;
          const ajuste = ajustesDemo.rpc(nome,args,v,usuario);
          if (ajuste !== undefined) return ajuste;
          const paginar = itens => itens.slice(args.p_offset ?? 0, (args.p_offset ?? 0) + (args.p_limite ?? 20));
          const mesmoPar = r => r.empresa === v.empresa && r.garagem_id === v.garagem_id;
          if (nome === "relatorio_pneus_escopo" && podeConsultar(v, "operacao.ler")) {
            return resposta(paginar(pneus.filter(mesmoPar).map(p => ({ ...p, uid: v.empresa + "-" + p.fogo }))));
          }
          if (nome === "listar_usuarios_frota_escopo" && podeConsultar(v, "acessos.ler")) {
            return resposta(paginar(linhas.filter(mesmoPar).map(({ usuario, perfil, ativo, revisao, habilitado }) => ({ usuario, perfil, ativo, revisao, habilitado }))));
          }
          if (nome === "consultar_auditoria_frota_escopo" && podeConsultar(v, "auditoria.ler")) {
            return resposta(paginar(eventos.filter(mesmoPar).sort((a,b) => b.ocorrido_em.localeCompare(a.ocorrido_em) || a.chave.localeCompare(b.chave))));
          }
          if (nome === "demo_listar_sucatas" && podeConsultar(v,"operacao.ler")) {
            const fila=fichas.filter(mesmoPar);
            return resposta({fichas:fila,motivos:motivosSucata,
              elegiveis:pneus.filter(p=>mesmoPar(p) && p.posicao==="ESTOQUE" && !["SUCATA","NA REFORMADORA"].includes(p.situacao)
                && !ajustesDemo.pendente(v,p.fogo) && !fila.some(f=>f.fogo===p.fogo && !["rejeitado","cancelado"].includes(f.estado)))});
          }
          if (nome === "registrar_sucata_pneu_decisao_escopo") {
            let p;
            const invalido=()=>({data:null,error:{code:"22023",message:"Ficha indisponível."}});
            try { p=validarDecisaoSucata({id:args.p_id,fogo:args.p_fogo,acao:args.p_acao,ficha:args.p_ficha,motivo:args.p_motivo,observacao:args.p_observacao}); }
            catch { return invalido(); }
            const exigido=["aprovar","rejeitar"].includes(p.acao)?"supervisor":"operador";
            if(v.perfil!==exigido) return falha();
            const assinatura=JSON.stringify([usuario,v.empresa,v.garagem_id,p]);
            const anterior=gravacoesSucata.get(p.id);
            if(anterior) return anterior.assinatura===assinatura ? resposta(anterior.ficha) : falha();
            const pneu=pneus.find(x=>mesmoPar(x)&&x.fogo===p.fogo);
            if(!pneu) return falha();
            let ficha=fichas.find(x=>mesmoPar(x)&&x.fogo===p.fogo&&!["rejeitado","cancelado"].includes(x.estado));
            if(p.acao==="analise"){
              if(ficha || ajustesDemo.pendente(v,p.fogo) || pneu.posicao!=="ESTOQUE" || ["SUCATA","NA REFORMADORA"].includes(pneu.situacao)) return invalido();
              ficha={id:crypto.randomUUID(),empresa:v.empresa,garagem_id:v.garagem_id,fogo:p.fogo,estado:"analise",
                criado_por:usuario,aprovado_por:null,motivo_codigo:null,observacao:p.observacao};
              fichas.push(ficha);
            }else{
              if(!ficha || ficha.id!==p.ficha || !acoesFicha(v.perfil,usuario,ficha).includes(p.acao)) return falha();
              if(p.acao==="aprovar"){
                if(!motivosSucata.some(m=>m.codigo===p.motivo)) return falha();
                Object.assign(ficha,{estado:"baixa_pendente",aprovado_por:usuario,motivo_codigo:p.motivo});
              }else if(p.acao==="baixar"){
                if(pneu.posicao!=="ESTOQUE" || ["SUCATA","NA REFORMADORA"].includes(pneu.situacao)) return invalido();
                ficha.estado="baixado";
                pneu.situacao="SUCATA";
              }else ficha.estado=p.acao==="rejeitar"?"rejeitado":"cancelado";
            }
            ficha.ultima_justificativa=p.observacao;
            gravacoesSucata.set(p.id,{assinatura,ficha:ficha.id});
            eventos.push({chave:"sucata:"+p.id,modulo:"sucata",acao:p.acao,empresa:v.empresa,garagem_id:v.garagem_id,
              ocorrido_em:new Date().toISOString(),responsavel:usuario,origem_responsavel:"usuario"});
            return resposta(ficha.id);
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
