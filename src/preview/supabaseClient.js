// Isolated browser data for the Stage 1 preview. No network client is installed here.
const categorias = [
  ["Sucatas", "status_pneu", "SUCATA", 10],
  ["Aguardando reforma", "status_pneu", "PARA REFORMAR", 20],
  ["Aguardando conserto", "status_pneu", "PARA CONSERTO", 20],
  ["Meia-vida", "vida", "MEIA VIDA|MEIA-VIDA", 30],
  ["Novos", "vida", "NOVO|N", 40],
  ["Reformados", "vida", "REFORMADO|1REF|2REF|3REF|4REF|R1|R2|R3|R4", 40],
].map(([nome, campo, valor, prioridade]) => ({ nome, campo, valor, prioridade }));
const estoque = (uid, vida, campos = {}) => ({
  uid: "DEMO-" + uid, "Emp": "DEMO", "Nr Pneu": String(uid).padStart(5, "0"),
  dot: "0126", marca: "Marca exemplo", medida: "275/80R22,5", vida,
  sulco_atual: 8, garagem: "Garagem Demo", posicao: "ESTOQUE",
  localizacao: "Borracharia Demo", status_pneu: "DISPONÍVEL", ...campos,
});
const tabelas = {
  pneus: [
    estoque(1, "NOVO"), estoque(2, "NOVO"), estoque(3, "1REF"), estoque(4, "MEIA VIDA"),
    estoque(5, "2REF", { garagem: "Garagem Norte" }),
    estoque(6, "1REF", { posicao: "DD", sulco_atual: 4 }),
    estoque(7, "1REF", { posicao: "DE", sulco_atual: 4 }),
    estoque(8, "2REF", { status_pneu: "PARA REFORMAR" }),
    estoque(9, "2REF", { status_pneu: "PARA CONSERTO" }),
    estoque(10, "3REF", { status_pneu: "SUCATA" }),
  ],
  carros: [1, 2, 3, 4, 5].map(id => ({ id, status: id < 5 ? "ATIVO" : "INATIVO" })),
  calibragem: [8, 22, 44].map((dias, i) => ({
    id: i + 1, id_carro: i + 1, data_calibragem: new Date(Date.now() - dias * 86400000).toISOString().slice(0, 10),
  })),
  itens_coleta: [{ id: 1, status_item: "NA REFORMADORA" }, { id: 2, status_item: "ENTREGUE" }],
  estoque_localizacoes: [{ nome: "Estoque", campo: "posicao", valor: "ESTOQUE" }],
  estoque_categorias: categorias,
  estoque_conferencias: [],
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
      if (!operador() || !["estoque_localizacoes", "estoque_categorias"].includes(tabela)) return falha("Acesso de operador necessário.");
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
  const regras = [...tabelas.estoque_categorias].sort((a, b) => a.prioridade - b.prioridade || comparar(a.nome, b.nome));
  const totais = new Map([...regras.map(r => [r.nome, 0]), ["Sem classificação", 0]]);
  for (const pneu of tabelas.pneus) {
    if (normalizar(pneu[local.campo]) !== normalizar(local.valor)
      || normalizar(pneu.garagem) !== normalizar(p_garagem)
      || normalizar(pneu.medida) !== normalizar(p_medida)) continue;
    const nome = regras.find(r => r.valor.split("|").some(v => normalizar(v) === normalizar(pneu[r.campo])))?.nome ?? "Sem classificação";
    totais.set(nome, totais.get(nome) + 1);
  }
  return [...totais].sort(([a], [b]) => comparar(a, b)).map(([categoria, sistema]) => ({ categoria, sistema }));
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
    if (nome === "estimar_estoque") return responder(saldo(args));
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
