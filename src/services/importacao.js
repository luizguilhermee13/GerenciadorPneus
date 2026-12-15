export const esquemas = {
  pneus:{nome:"Cadastro de pneus", obrig:["empresa","fogo"], extras:["uid","dot","marca","medida","vida"], chave:["empresa","fogo"]},
  carros:{nome:"Cadastro de veículos", obrig:["prefixo"], extras:["garagem","tipo","ano"], chave:["prefixo"]},
  sulco:{nome:"Sulcos do dia", obrig:["empresa","fogo","prefixo","posicao","data","mm"], extras:["km"], chave:["empresa","fogo","posicao","data","mm","km"]},
  calibragem:{nome:"Calibragens do dia", obrig:["empresa","fogo","prefixo","posicao","data","antes","depois"], extras:[], chave:["empresa","fogo","posicao","data","antes","depois"]},
  notas:{nome:"Notas com um item e uma parcela", obrig:["numero","emissao","empresa","garagem","fornecedor","categoria","descricao",
    "quantidade","unitario","total","condicao","vencimento"], extras:["serie"], chave:["empresa","fornecedor","serie","numero"]},
};
export const formula = Symbol("fórmula");
const maxLinhas = 501;
const maxColunas = 150;
const normalizar = v => String(v).normalize("NFD").replace(/\p{Diacritic}/gu,"").toLowerCase().replace(/[^a-z0-9]/g,"");
const aliases = {
  numero:["numero nf","nota fiscal"], empresa:["emp","cod empresa"], fogo:["nr pneu","numero de fogo","codigo pneu"],
  prefixo:["carro","veiculo","numero carro"], emissao:["data emissao","emissao nf","dt emissao"],
  unitario:["valor unitario","custo"], total:["valor total","custo total"], quantidade:["qtd","qtde"],
  categoria:["servico","tipo servico"], mm:["sulco","sulco mm"], antes:["cal antiga","pressao anterior"],
  depois:["cal nova","pressao atual"], posicao:["posicao pneu"], km:["km rodada","km percorrida"], dot:["nr dot"],
};

export function sugerir(campo, cabecalho) {
  const candidatos = [campo,...(aliases[campo] ?? [])].map(normalizar);
  return cabecalho.findIndex(v => typeof v === "string" && candidatos.includes(normalizar(v)));
}

export function lerCSV(texto) {
  texto = texto.replace(/^\ufeff/,"");
  const primeira = texto.split(/\r?\n/,1)[0].replace(/"(?:[^"]|"")*"/g,"");
  const sep = [";",",","\t"].sort((a,b)=>primeira.split(b).length-primeira.split(a).length)[0];
  const linhas = [];
  let linha = [], campo = "", aspas = false;
  for (let i=0;i<texto.length;i++) {
    const c = texto[i];
    if (c === '"') {
      if (aspas && texto[i+1] === '"') { campo += '"'; i++; }
      else if (aspas || !campo) aspas = !aspas;
      else campo += c;
    } else if (!aspas && (c === sep || c === "\n" || c === "\r")) {
      linha.push(campo); campo="";
      if (linha.length > maxColunas) throw Error("Até 150 colunas por arquivo.");
      if (c !== sep) {
        if (linha.some(v=>v.trim())) linhas.push(linha);
        linha=[];
        if (c === "\r" && texto[i+1] === "\n") i++;
      }
    } else campo += c;
    if (linhas.length > maxLinhas) throw Error("Divida o arquivo em lotes de até 500 registros.");
  }
  if (aspas) throw Error("O CSV tem aspas sem fechamento.");
  if (campo || linha.length) linhas.push([...linha,campo]);
  if (linhas.length > maxLinhas || linhas.at(-1)?.length > maxColunas) throw Error("O arquivo excede o limite de linhas ou colunas.");
  return linhas;
}

export async function lerArquivo(arquivo) {
  if (arquivo.size > 3*1024*1024) throw Error("Use arquivos de até 3 MB.");
  if (/\.csv$/i.test(arquivo.name)) return [{ nome:"CSV", linhas:lerCSV(await arquivo.text()) }];
  if (!/\.xlsx$/i.test(arquivo.name)) throw Error("Selecione CSV ou XLSX.");
  // ExcelJS 4.x usa CommonJS no Node e pode expor Workbook via default no Vite.
  const excel = await import("exceljs");
  const Workbook = excel.Workbook ?? excel.default?.Workbook;
  if (typeof Workbook !== "function") throw Error("Leitor XLSX indisponível.");
  const wb = new Workbook();
  await wb.xlsx.load(await arquivo.arrayBuffer());
  return wb.worksheets.map(ws => {
    if (ws.actualRowCount > maxLinhas || ws.columnCount > maxColunas || ws.rowCount > 5000)
      return { nome:ws.name, erro:"A aba excede o limite de 500 registros ou 150 colunas." };
    const linhas = [];
    ws.eachRow(row => {
      linhas.push(Array.from({length:row.cellCount},(_,i) => {
        const cell = row.getCell(i+1), v = cell.value;
        if (v instanceof Date) return v.toISOString().slice(0,10);
        if (v && typeof v==="object" && ("formula" in v || "sharedFormula" in v)) return formula;
        if (typeof v==="number" && Number.isInteger(v) && /^0{2,}$/.test(cell.numFmt ?? "")) return String(v).padStart(cell.numFmt.length,"0");
        return cell.text ?? "";
      }));
    });
    return { nome:ws.name,linhas };
  });
}

function dataISO(v) {
  const br = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(v);
  const iso = br ? br[3]+"-"+br[2].padStart(2,"0")+"-"+br[1].padStart(2,"0") : v;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso)) return null;
  const d = new Date(iso);
  return Number.isFinite(d.getTime()) && d.toISOString().slice(0,10)===iso ? iso : null;
}

function decimal(v, casas) {
  v = v.replace(/R\$|\s/g,"");
  if (v.includes(",")) {
    if (!/^\d+(?:\.\d{3})*,\d+$/.test(v)) return null;
    v = v.replaceAll(".","").replace(",",".");
  }
  const m = /^(\d+)(?:\.(\d+))?$/.exec(v);
  if (!m || (m[2]?.length ?? 0)>casas || !Number.isFinite(Number(v))) return null;
  return Number(v).toFixed(casas);
}
const datas = ["data","emissao","vencimento"];
const numeros = { mm:3, km:3, antes:3, depois:3, quantidade:3, unitario:4, total:2, ano:0 };
export const chaveRegistro = (registro, campos) => JSON.stringify(campos.map(k=>String(registro[k] ?? "").trim()));
export function validarLinhas(tipo,linhas,mapa,hoje,esquema=esquemas[tipo]) {
  const {obrig,extras,chave} = esquema;
  const vistos = new Set();
  return linhas.map((linha,i) => {
    const registro = {}, erros = [];
    for (const k of [...obrig,...extras]) {
      const valor = linha[mapa[k]];
      if (valor===formula) { erros.push(k+": fórmulas não são importadas"); continue; }
      const v = String(valor ?? "").trim();
      if (!v) { if (obrig.includes(k)) erros.push(k+": obrigatório"); continue; }
      registro[k] = datas.includes(k) ? dataISO(v) : k in numeros ? decimal(v,numeros[k]) :
        k==="medida" ? v.toUpperCase().replace(/\s+/g,"").replace(".",",") : k==="posicao" ? v.toUpperCase() : v;
      if (registro[k]===null) erros.push(k+": formato inválido");
    }
    if (["sulco","calibragem"].includes(tipo) && registro.data!==hoje) erros.push("Somente medições do dia.");
    if (tipo==="calibragem" && !(Number(registro.depois)>0)) erros.push("Pressão atual deve ser positiva.");
    if (tipo==="notas" && (registro.vencimento<registro.emissao || !(Number(registro.total)>0))) erros.push("Total ou vencimento inválido.");
    const id = chaveRegistro(registro,chave);
    if (!erros.length && vistos.has(id)) erros.push("Duplicado no arquivo");
    if (!erros.length) vistos.add(id);
    return { i, registro, erros };
  });
}
