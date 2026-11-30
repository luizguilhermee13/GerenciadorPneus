// Isolated browser data for the Stage 1 preview. No network client is installed here.
const categorias = [
  ["Sucatas", "status_pneu", "SUCATA", 10],
  ["Aguardando reforma", "status_pneu", "PARA REFORMAR", 20],
  ["Aguardando conserto", "status_pneu", "PARA CONSERTO", 20],
  ["Meia-vida", "vida", "MEIA VIDA|MEIA-VIDA", 30],
  ["Novos", "vida", "NOVO|N", 40],
  ["Reformados", "vida", "REFORMADO|@REFORMA", 40],
].map(([nome, campo, valor, prioridade]) => ({ nome, campo, valor, prioridade }));
const estoque = (uid, vida, campos = {}) => ({
  uid: "DEMO-" + uid, "Emp": "DEMO", "Nr Pneu": String(uid).padStart(5, "0"),
  dot: "0126", marca: "Marca exemplo", medida: "275/80R22,5", vida,
  sulco_atual: 8, garagem: "Garagem Demo", posicao: "ESTOQUE",
  localizacao: "Borracharia Demo", status_pneu: "DISPONÍVEL", ...campos,
});
const carroId = numero => "00000000-0000-4000-8000-" + String(numero).padStart(12, "0");
const tabelas = {
  pneus: [
    estoque(1, "NOVO"), estoque(2, "NOVO"), estoque(3, "1REF"), estoque(4, "MEIA VIDA"),
    estoque(5, "R7", { garagem: "Garagem Norte" }),
    estoque(6, "1REF", { posicao: "DD", sulco_atual: 4 }),
    estoque(7, "1REF", { posicao: "DE", sulco_atual: 4 }),
    estoque(8, "2REF", { status_pneu: "PARA REFORMAR" }),
    estoque(9, "2REF", { status_pneu: "PARA CONSERTO" }),
    estoque(10, "3REF", { status_pneu: "SUCATA" }),
  ],
  carros: [1, 2, 3, 4, 5].map(id => ({ id: carroId(id), numero_carro: "DEMO-" + (1000 + id), garagem_nome: "Garagem Demo", tipo: "Ônibus", ano: 2020, status: id < 5 ? "ATIVO" : "INATIVO" })),
  calibragem: [8, 22, 44].map((dias, i) => ({
    id: i + 1, id_carro: carroId(i + 1), data_calibragem: new Date(Date.now() - dias * 86400000).toISOString().slice(0, 10),
  })),
  itens_coleta: [
    { id: "1", status_item: "NA REFORMADORA", pneu_uid: "DEMO-9", empresa_pneu: "DEMO", numero_fogo: "00009", motivo_saida: "CONSERTO" },
    { id: "2", status_item: "ENTREGUE", pneu_uid: "DEMO-3", empresa_pneu: "DEMO", numero_fogo: "00003", motivo_saida: "REFORMA",
      data_entrega: new Date().toISOString().slice(0, 10), coletas: { numero_nota: "DEMO-01", id_reformadora: 1 } },
  ],
  empresas_reformadoras: [{ id: 1, nome: "Reformadora Demo" }],
  pneu_motivos_sucata: [{ codigo: "DEMO-01", descricao: "Dano na lateral", regiao: "Lateral", motivo_sistema: "LATERAL" }],
  pneu_sucatas: [],
  coletas: [],
  estoque_localizacoes: [{ nome: "Estoque", campo: "posicao", valor: "ESTOQUE" }],
  estoque_categorias: categorias,
  estoque_conferencias: [],
  pneu_montagens: [
    { pneu_uid: "DEMO-6", carro_id: carroId(1), posicao: "DD" },
    { pneu_uid: "DEMO-7", carro_id: carroId(1), posicao: "DE" },
  ],
  pneu_classificacoes: [{ pneu_uid: "DEMO-6", core: true }],
  pneu_eventos: [],

};
let sessao = null;
const listeners = new Set();
const responder = (data, count = null) => ({ data, error: null, count });
const falha = (message, code = "42501") => ({ data: null, count: null, error: { message, code } });
const normalizar = value => String(value ?? "").trim().toUpperCase();
const operador = () => sessao?.user.app_metadata.frota_perfil === "operador";
const comparar = (a, b) => a < b ? -1 : a > b ? 1 : 0;

function emitir(evento) {
  for (const listener of listeners) listener(evento, sessao);
}

function consulta(tabela) {
  const filtros = [];
  const ordenacao = [];
  let inicio = 0;
  let fim;
  let head = false;
  let contagem = false;
  return {
    select(_colunas, options = {}) {
      head = options.head;
      contagem = options.count === "exact";
      return this;
    },
    eq(campo, valor) { filtros.push(d => d[campo] === valor); return this; },
    in(campo, valores) { filtros.push(d => valores.includes(d[campo])); return this; },
    gt(campo, valor) { filtros.push(d => d[campo] > valor); return this; },
    gte(campo, valor) { filtros.push(d => Date.parse(d[campo]) >= Date.parse(valor)); return this; },
    lte(campo, valor) { filtros.push(d => Date.parse(d[campo]) <= Date.parse(valor)); return this; },
    ilike(campo, valor) {
      const termo = normalizar(valor.replaceAll("%", ""));
      filtros.push(d => valor.includes("%") ? normalizar(d[campo]).includes(termo) : normalizar(d[campo]) === termo);
      return this;
    },
    order(campo, { ascending = true } = {}) { ordenacao.push([campo, ascending]); return this; },
    limit(valor) { fim = valor; return this; },
    range(de, ate) { inicio = de; fim = ate + 1; return this; },
    abortSignal() { return this; },
    then(resolve, reject) {
      return Promise.resolve().then(() => {
        if (!sessao || !Object.hasOwn(tabelas, tabela)) return falha("Consulta indisponível na demonstração.");
        const linhas = tabelas[tabela].filter(d => filtros.every(filtro => filtro(d)));
        linhas.sort((a, b) => {
          for (const [campo, crescente] of ordenacao) {
            const ordem = comparar(a[campo], b[campo]);
            if (ordem) return crescente ? ordem : -ordem;
          }
          return 0;
        });
        return responder(head ? null : structuredClone(linhas.slice(inicio, fim)), contagem ? linhas.length : null);
      }).then(resolve, reject);
    },
    async upsert(registro) {
      if (!operador() || !["estoque_localizacoes", "estoque_categorias", "pneu_motivos_sucata"].includes(tabela)) return falha("Acesso de operador necessário.");
      if (tabela === "pneu_motivos_sucata") {
        tabelas[tabela] = [...tabelas[tabela].filter(d => d.codigo !== registro.codigo), { ...registro }];
        return responder(null);
      }
      if (!registro.nome || !registro.valor || registro.nome === "Sem classificação") {
        return falha("Informe um nome válido e o valor da configuração.", "22023");
      }
      tabelas[tabela] = [...tabelas[tabela].filter(d => d.nome !== registro.nome), { ...registro }];
      return responder(null);
    },
  };
}

function saldo({ p_local, p_garagem, p_medida }) {
  const local = tabelas.estoque_localizacoes.find(l => l.nome === p_local);
  if (!local) return [];
  const regras = [...tabelas.estoque_categorias].sort((a, b) => Number(a.campo !== "status_pneu") - Number(b.campo !== "status_pneu") || a.prioridade - b.prioridade || comparar(a.nome, b.nome));
  const totais = new Map([...regras.map(r => [r.nome, 0]), ["Sem classificação", 0]]);
  for (const pneu of tabelas.pneus) {
    if (normalizar(pneu[local.campo]) !== normalizar(local.valor)
      || normalizar(pneu.garagem) !== normalizar(p_garagem)
      || normalizar(pneu.medida) !== normalizar(p_medida)) continue;
    const nome = regras.find(r => r.valor.split("|").some(v => normalizar(v) === normalizar(pneu[r.campo]) ||
      (r.campo === "vida" && normalizar(v) === "@REFORMA" && /^(R[1-9]\d*|[1-9]\d*\s*REF)$/.test(normalizar(pneu.vida)))))?.nome ?? "Sem classificação";
    totais.set(nome, totais.get(nome) + 1);
  }
  return [...totais].sort(([a], [b]) => comparar(a, b)).map(([categoria, sistema]) => ({ categoria, sistema }));
}

function operacao({ p_empresa, p_fogo, p_carro, p_posicao, p_tipo, p_dados, p_observacao }) {
  if (!operador()) return falha("Acesso de operador necessário.");
  const pneu = tabelas.pneus.find(p => p.Emp === p_empresa && p["Nr Pneu"] === p_fogo);
  if (!pneu) return falha("Pneu não encontrado para a empresa e o número de fogo.", "22023");
  const montagem = tabelas.pneu_montagens.find(m => m.pneu_uid === pneu.uid);
  let dados = { ...p_dados, marca: pneu.marca, medida: pneu.medida, vida: pneu.vida };
  if (p_tipo === "instalacao") {
    if (tabelas.pneu_sucatas.some(s => s.pneu_uid === pneu.uid && s.estado === "baixado")) return falha("Pneu baixado.");
    if (montagem || tabelas.pneu_montagens.some(m => m.carro_id === p_carro && m.posicao === p_posicao))
      return falha("A posição está ocupada.", "23505");
    const carro = tabelas.carros.find(c => c.id === p_carro);
    if (!carro || !["DD","DE","TDE","TDI","TEE","TEI"].includes(p_posicao)) return falha("Montagem inválida.", "22023");
    tabelas.pneu_montagens.push({ pneu_uid: pneu.uid, carro_id: p_carro, posicao: p_posicao });
    dados = { ...dados, posicao_anterior: pneu.posicao, localizacao_anterior: pneu.localizacao };
    Object.assign(pneu, { posicao: p_posicao, localizacao: null, garagem: carro.garagem_nome });
  } else if (p_tipo === "core") {
    if (typeof p_dados.core !== "boolean") return falha("Informe se o pneu é CORE.", "22023");
    tabelas.pneu_classificacoes = tabelas.pneu_classificacoes.filter(c => c.pneu_uid !== pneu.uid);
    tabelas.pneu_classificacoes.push({ pneu_uid: pneu.uid, core: p_dados.core });
    p_carro = montagem?.carro_id;
    p_posicao = montagem?.posicao;
  } else {
    if (montagem?.carro_id !== p_carro || montagem?.posicao !== p_posicao)
      return falha("A montagem atual não corresponde à posição selecionada.", "22023");
    if (p_tipo === "retirada") {
      const local = tabelas.estoque_localizacoes.find(l => l.nome === p_dados.destino);
      if (!local || !p_dados.garagem) return falha("Informe o destino.", "22023");
      tabelas.pneu_montagens = tabelas.pneu_montagens.filter(m => m.pneu_uid !== pneu.uid);
      Object.assign(pneu, { posicao: null, localizacao: null, garagem: p_dados.garagem, [local.campo]: local.valor });
    } else if (p_tipo === "sulco") {
      if (!Number.isFinite(p_dados.mm) || p_dados.mm < 0) return falha("Sulco inválido.", "22023");
      pneu.sulco_atual = p_dados.mm;
      if (p_dados.km != null) pneu.km_rodada = p_dados.km;
    } else if (p_tipo === "calibragem") {
      if (!(p_dados.antes >= 0 && p_dados.depois > 0)) return falha("Pressão inválida.", "22023");
    } else return falha("Operação indisponível.", "22023");
  }
  const id = crypto.randomUUID();
  tabelas.pneu_eventos.push({ id, pneu_uid: pneu.uid, empresa: pneu.Emp, fogo: pneu["Nr Pneu"], carro_id: p_carro,
    posicao: p_posicao, ocorrido_em: new Date().toISOString(), responsavel: "Operador demo", tipo: p_tipo,
    dados, observacao: p_observacao });
  return responder(id);
}

function sucata({ p_empresa, p_fogo, p_acao, p_motivo, p_observacao, p_foto }) {
  if (!operador()) return falha("Acesso de operador necessário.");
  const p = tabelas.pneus.find(item => item.Emp === p_empresa && item["Nr Pneu"] === p_fogo);
  if (!p) return falha("Pneu não encontrado.", "22023");
  const ficha = tabelas.pneu_sucatas.find(r => r.pneu_uid === p.uid);
  const agora = new Date().toISOString();
  if (p_acao === "analise" && !ficha) {
    const id = crypto.randomUUID();
    tabelas.pneu_sucatas.push({
      id, pneu_uid: p.uid, empresa: p.Emp, fogo: p["Nr Pneu"], estado: "analise",
      criado_em: agora, observacao: p_observacao, foto_url: p_foto,
      dados: { vida: p.vida, marca: p.marca, medida: p.medida, dot: p.dot, km: p.km_rodada,
        reformas_vinculadas: tabelas.itens_coleta.filter(item =>
          item.pneu_uid === p.uid && item.status_item === "ENTREGUE" && item.motivo_saida === "REFORMA").length },
    });
    return responder(id);
  }
  if (p_acao === "aprovar" && ficha?.estado === "analise") {
    const motivo = tabelas.pneu_motivos_sucata.find(m => m.codigo === p_motivo);
    if (!motivo) return falha("Escolha um motivo.", "22023");
    Object.assign(ficha, { estado: "baixa_pendente", motivo_codigo: motivo.codigo, aprovado_em: agora });
    Object.assign(ficha.dados, { motivo: motivo.descricao, regiao: motivo.regiao, motivo_sistema: motivo.motivo_sistema });
  } else if (p_acao === "baixar" && ficha?.estado === "baixa_pendente") {
    if (tabelas.pneu_montagens.some(m => m.pneu_uid === p.uid)
      || tabelas.itens_coleta.some(item => item.pneu_uid === p.uid && item.status_item === "NA REFORMADORA")) {
      return falha("Retire o pneu do veículo ou conclua a coleta antes da baixa.", "22023");
    }
    Object.assign(ficha, { estado: "baixado", baixado_em: agora });
    p.status_pneu = "SUCATA";
  } else return falha("A transição solicitada não está disponível.", "22023");
  return responder(ficha.id);
}

function enviarColeta({ pedido, nota, envio, reformadora, linhas }) {
  if (!operador()) return falha("Acesso de operador necessário.");
  if (tabelas.coletas.some(c => c.id === pedido)) return responder(pedido);
  const localizados = linhas.map(l => tabelas.pneus.find(p => p.Emp === l.empresa && p["Nr Pneu"] === l.fogo));
  if (localizados.some(p => !p || tabelas.pneu_sucatas.some(s => s.pneu_uid === p.uid && s.estado === "baixado"))) {
    return falha("Selecione um pneu disponível do catálogo fictício.", "22023");
  }
  const coleta = { id: pedido, numero_nota: nota, data_envio: envio, id_reformadora: reformadora };
  tabelas.coletas.push(coleta);
  for (const [i, linha] of linhas.entries()) {
    tabelas.itens_coleta.push({
      id: crypto.randomUUID(), status_item: "NA REFORMADORA", pneu_uid: localizados[i].uid,
      empresa_pneu: linha.empresa, numero_fogo: linha.fogo, motivo_saida: linha.motivo, coletas: coleta,
    });
  }
  return responder(pedido);
}

export const supabase = {
  auth: {
    onAuthStateChange(listener) {
      listeners.add(listener);
      queueMicrotask(() => { if (listeners.has(listener)) listener("INITIAL_SESSION", sessao); });
      return { data: { subscription: { unsubscribe: () => listeners.delete(listener) } } };
    },
    entrarPreview(perfil) {
      sessao = { user: { app_metadata: { frota_perfil: perfil } } };
      emitir("SIGNED_IN");
    },
    async signOut() {
      sessao = null;
      emitir("SIGNED_OUT");
      return responder(null);
    },
  },
  from: consulta,
  async rpc(nome, args) {
    if (!sessao) return falha("Entre na demonstração.");
    if (nome === "registrar_sucata_pneu") return sucata(args);
    if (nome === "registrar_coleta_frota_v2") return enviarColeta(args);
    if (nome === "resumo_sucatas") {
      const totais = new Map();
      for (const ficha of tabelas.pneu_sucatas.filter(r => r.estado === "baixado")) {
        const km = Math.floor(ficha.dados.km / 10000) * 10000;
        const valor = args.p_grupo === "mes" ? ficha.baixado_em.slice(0, 7)
          : args.p_grupo === "km" ? ficha.dados.km == null ? null : km + " a " + (km + 9999) + " km"
          : ficha.dados[args.p_grupo];
        const grupo = valor || "Não informado";
        totais.set(grupo, (totais.get(grupo) ?? 0) + 1);
      }
      return responder([...totais].map(([grupo, quantidade]) => ({ grupo, quantidade }))
        .sort((a, b) => b.quantidade - a.quantidade || comparar(a.grupo, b.grupo)).slice(0, 20));
    }
    if (nome === "estimar_estoque") return responder(saldo(args));
    if (nome === "resumo_pneus_montados") {
      const sulcos = new Map();
      let core = 0, semClassificacao = 0;
      for (const { pneu_uid } of tabelas.pneu_montagens) {
        const mm = tabelas.pneus.find(p => p.uid === pneu_uid)?.sulco_atual;
        const classe = tabelas.pneu_classificacoes.find(c => c.pneu_uid === pneu_uid);
        if (classe?.core) core++;
        if (!classe) semClassificacao++;
        if (mm != null && mm >= 0) sulcos.set(mm, (sulcos.get(mm) ?? 0) + 1);
      }
      return responder({ montados: tabelas.pneu_montagens.length, core, sem_classificacao: semClassificacao,
        sulcos: [...sulcos].sort(([a], [b]) => a - b).map(([mm, quantidade]) => ({ mm, quantidade })) });
    }
    if (nome === "registrar_operacao_pneu") return operacao(args);
    if (nome !== "registrar_conferencia_estoque" || !operador()) return falha("Acesso de operador necessário.");
    if (tabelas.estoque_conferencias.some(c => c.id === args.p_id)) return responder(args.p_id);
    const esperado = saldo(args);
    const linhas = args.p_linhas;
    if (!esperado.length || esperado.length !== linhas.length || !esperado.every((l, i) => {
      return l.categoria === linhas[i].categoria && l.sistema === linhas[i].sistema
        && Number.isSafeInteger(linhas[i].fisico) && linhas[i].fisico >= 0;
    })) return falha("Atualize a prévia e confira as quantidades.", "22023");
    tabelas.estoque_conferencias.push({
      id: args.p_id, criado_em: new Date().toISOString(), localizacao: args.p_local,
      garagem: args.p_garagem, medida: args.p_medida, observacao: args.p_observacao, linhas: structuredClone(linhas),
    });
    return responder(args.p_id);
  },
};
