export const modulos = {
  movimentacoes: { titulo: "Movimentações", campos: [
    ["empresa", "Empresa"], ["numero_fogo", "Número de fogo"], ["destino", "Nova posição"]
  ] },
  calibragem: { titulo: "Calibragem", campos: [
    ["empresa", "Empresa"], ["numero_fogo", "Número de fogo"], ["pressao", "Pressão medida (PSI)", "number", 0.1]
  ] },
  "controle-km": { titulo: "Controle de KM", campos: [
    ["carro", "Número do carro"], ["odometro", "Odômetro (km)", "number", 1]
  ] },
  equipamentos: { titulo: "Equipamentos", campos: [
    ["equipamento", "Identificação do equipamento"], ["situacao", "Situação", ["Em uso", "Em manutenção", "Disponível", "Baixado"]]
  ] }
};

function elemento(tag, texto) {
  const node = document.createElement(tag);
  if (texto !== undefined) node.textContent = texto;
  return node;
}

// O mesmo formulário é usado com o Supabase e com o armazenamento de demonstração.
export function abrirPainel(root, tipo, repositorio) {
  const { titulo, campos } = modulos[tipo];
  let ativo = true;
  let pagina = 0;
  let ocupado = false;
  let pedido = crypto.randomUUID();
  const tamanho = 20;
  const form = elemento("form");
  const aviso = elemento("p");
  aviso.setAttribute("role", "status");
  const historico = elemento("section");
  const enviar = elemento("button", "Salvar registro");
  const camposForm = [...campos, ["observacao", "Observação (opcional)"]];
  for (const [nome, rotulo, formato, passo] of camposForm) {
    const label = elemento("label", rotulo);
    const input = elemento(Array.isArray(formato) ? "select" : "input");
    if (Array.isArray(formato)) {
      for (const opcao of formato) input.append(new Option(opcao, opcao));
    } else {
      input.type = formato || "text";
      if (formato === "number") {
        input.step = passo;
        input.min = nome === "pressao" ? "0.1" : "0";
      } else input.maxLength = nome === "observacao" ? 500 : 100;
    }
    input.name = nome;
    input.required = nome !== "observacao";
    label.append(input);
    form.append(label);
  }
  form.append(enviar);
  root.replaceChildren(elemento("h1", titulo), form, aviso, historico);

  let versao = 0;
  async function carregar() {
    const atual = ++versao;
    historico.replaceChildren(elemento("p", "Carregando histórico…"));
    try {
      const linhas = await repositorio.listar(tipo, pagina * tamanho, tamanho + 1);
      if (!ativo || atual !== versao) return;
      historico.replaceChildren(elemento("h2", "Histórico de " + titulo.toLowerCase()));
      if (!linhas.length) historico.append(elemento("p", "Nenhum registro nesta página."));
      const colunas = [["criado_em", "Data"], ...campos];
      if (tipo === "movimentacoes") colunas.splice(3, 0, ["origem", "Posição anterior"]);
      colunas.push(["observacao", "Observação"]);
      if (linhas.length) {
        const tabela = elemento("table");
        const header = tabela.createTHead().insertRow();
        for (const [, rotulo] of colunas) header.append(elemento("th", rotulo));
        const body = tabela.createTBody();
        for (const linha of linhas.slice(0, tamanho)) {
          const tr = body.insertRow();
          for (const [chave] of colunas) {
            tr.insertCell().textContent = chave === "criado_em"
              ? new Date(linha[chave]).toLocaleString("pt-BR") : linha[chave] ?? "—";
          }
        }
        historico.append(tabela);
      }
      for (const [texto, destino, disponivel] of [
        ["Anterior", pagina - 1, pagina > 0],
        ["Próxima", pagina + 1, linhas.length > tamanho]
      ]) {
        if (!disponivel) continue;
        const botao = elemento("button", texto);
        botao.onclick = () => { pagina = destino; carregar(); };
        historico.append(botao);
      }
      const imprimir = elemento("button", "Imprimir histórico desta página");
      imprimir.onclick = () => window.print();
      historico.append(imprimir);
    } catch (erro) {
      if (!ativo || atual !== versao) return;
      const tentar = elemento("button", "Tentar novamente");
      tentar.onclick = carregar;
      historico.replaceChildren(elemento("p", "Falha ao consultar histórico. " + erro.message), tentar);
    }
  }
  form.oninput = () => { pedido = crypto.randomUUID(); };
  form.onsubmit = async (event) => {
    event.preventDefault();
    if (ocupado) return;
    const registro = { id: pedido, tipo };
    for (const [nome, , formato] of camposForm) {
      const valor = form.elements[nome].value.trim();
      if (!valor && nome !== "observacao") {
        aviso.textContent = "Preencha todos os campos obrigatórios.";
        return;
      }
      registro[nome] = formato === "number" ? Number(valor) : valor || null;
    }
    ocupado = true;
    for (const input of form.elements) input.disabled = true;
    aviso.textContent = "Salvando…";
    try {
      await repositorio.salvar(registro);
      if (!ativo) return;
      pedido = crypto.randomUUID();
      form.reset();
      aviso.textContent = "Registro salvo.";
      pagina = 0;
      await carregar();
    } catch (erro) {
      if (ativo) aviso.textContent = "Falha ao salvar. " + erro.message;
    } finally {
      ocupado = false;
      for (const input of form.elements) input.disabled = false;
    }
  };
  carregar();
  return () => { ativo = false; };
}

const chaveDemo = "gerenciador-pneus.operacoes.demo.v1";

export const demonstracao = {
  async listar(tipo, inicio, limite) {
    const dados = JSON.parse(localStorage.getItem(chaveDemo) || "[]");
    return dados.filter(item => item.tipo === tipo).slice(inicio, inicio + limite);
  },
  async salvar(registro) {
    const dados = JSON.parse(localStorage.getItem(chaveDemo) || "[]");
    if (dados.some(item => item.id === registro.id)) return;
    const item = { ...registro, criado_em: new Date().toISOString() };
    if (item.tipo === "movimentacoes" || item.tipo === "calibragem") {
      if (item.empresa !== "27" || item.numero_fogo !== "00123") {
        throw new Error("Use o pneu de exemplo da empresa 27, fogo 00123.");
      }
    }
    if (item.tipo === "movimentacoes") {
      item.origem = dados.find(r => r.tipo === item.tipo)?.destino || "ESTOQUE";
      if (item.origem === item.destino) throw new Error("O pneu já está nessa posição.");
    }
    if (item.tipo === "controle-km") {
      if (item.carro !== "1001") throw new Error("Use o carro de exemplo 1001.");
      const anterior = dados.find(r => r.tipo === item.tipo);
      if (anterior && item.odometro < anterior.odometro) throw new Error("Leitura inferior à anterior.");
    }
    localStorage.setItem(chaveDemo, JSON.stringify([item, ...dados]));
  }
};
