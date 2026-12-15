import { textoSeguro } from "./valores";
import { supabase } from "./supabaseClient";

export { hoje, brl, centavos, centavosItem, moeda } from "./valores";

export async function obter(query) {
  const { data, error } = await query;
  if (error) throw error;
  return data;
}

export async function todas(tabela, campos = "*", filtrar = q => q, chave = "id") {
  const dados = [];
  for (;;) {
    let q = filtrar(supabase.from(tabela).select(campos)).order(chave).limit(500);
    if (dados.length) q = q.gt(chave, dados.at(-1)[chave]);
    const lote = await obter(q);
    if (!lote.length) return dados;
    dados.push(...lote);
  }
}

export function aviso(erro) {
  if (erro.code === "42501") return "Seu perfil não pode realizar esta operação.";
  if (erro.code === "23505") return "Já existe um registro com a mesma identificação.";
  if (["42P01", "PGRST202", "PGRST205"].includes(erro.code)) return "Aplique a migração da Etapa 4 em homologação para abrir este módulo.";
  if (/fetch|network/i.test(erro.message ?? "")) return "Falha de conexão com o Supabase.";
  return erro.message || "Não foi possível concluir.";
}

function download(conteudo, tipo, nome) {
  const href = URL.createObjectURL(new Blob([conteudo], { type: tipo }));
  const a = document.createElement("a");
  a.href = href;
  a.download = nome;
  a.click();
  setTimeout(() => URL.revokeObjectURL(href), 1000);
}

export async function exportar(nome, formato, linhas) {
  if (formato === "csv") {
    const csv = linhas.map(l => l.map(v => '"' + String(textoSeguro(v) ?? "").replaceAll('"', '""') + '"').join(";")).join("\r\n");
    download("\ufeff" + csv, "text/csv;charset=utf-8", nome + ".csv");
    return;
  }
  const { Workbook } = await import("exceljs");
  const wb = new Workbook();
  const ws = wb.addWorksheet("Relatório");
  ws.addRows(linhas.map(l => l.map(textoSeguro)));
  ws.getRow(1).font = { bold: true };
  ws.views = [{ state: "frozen", ySplit: 1 }];
  download(await wb.xlsx.writeBuffer(), "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", nome + ".xlsx");
}
