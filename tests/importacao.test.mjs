import { prepararCadastrosEscopo, prepararCSVImportacaoEscopo, prepararLinhasImportacaoEscopo, lerAbasImportacaoEscopo, tiposImportacaoEscopo } from "../src/services/logisticaEscopo.js";
import assert from "node:assert/strict";
import test from "node:test";
import { centavosItem, textoSeguro } from "../src/services/valores.js";
import { formula, lerCSV, sugerir, validarLinhas } from "../src/services/importacao.js";

test("CSV preserva texto, zeros, separador brasileiro e quebras entre aspas", () => {
  const [[...cab], primeira, segunda] = lerCSV('\ufeffEmp.;Nr. Pneu;Marca;Medida\r\n027;00031;"Marca; A";275/80R22,5\r\n27;00031;"Marca\nlinha 2";275/80R22.5');
  const mapa = Object.fromEntries(["empresa","fogo","marca","medida"].map(k=>[k,sugerir(k,cab)]));
  const rows = validarLinhas("pneus",[primeira,segunda],mapa,"2026-11-30");
  assert.deepEqual(rows.map(r=>r.erros),[[],[]]);
  assert.equal(rows[0].registro.empresa,"027");
  assert.equal(rows[0].registro.fogo,"00031");
  assert.equal(rows[1].registro.medida,"275/80R22,5");
});
test("mapeamento detecta duplicidade, fórmula, data impossível e divergência de contagem", () => {
  const rows = validarLinhas("pneus",[["27","001"],["27","001"],["27",formula]],{empresa:0,fogo:1},"2026-11-30");
  assert.match(rows[1].erros.join(),/Duplicado/);
  assert.match(rows[2].erros.join(),/fórmulas/);
  const [medicao] = validarLinhas("sulco",[["27","001","009","DD","31/11/2026","7,2"]],{empresa:0,fogo:1,prefixo:2,posicao:3,data:4,mm:5},"2026-11-30");
  assert.match(medicao.erros.join(),/data: formato inválido/);
  assert.equal(medicao.registro.mm,"7.200");
});
test("valores monetários arredondam por item e texto perigoso é neutralizado", () => {
  assert.equal(centavosItem("1","10.005"),1001);
  assert.equal(centavosItem("1.005","1"),101);
  assert.equal(textoSeguro("  =1+1"),"'  =1+1");
  assert.equal(textoSeguro("\t@A1"),"'\t@A1");
  assert.equal(textoSeguro(-4),-4);
  assert.equal(textoSeguro("0004"),"0004");
});

test("a evolução da reformadora conta cada item no dia ou mês correspondente", async () => {
  const { calcularIndicadores } = await import("../src/pages/Reformadora/indicadores.js");
  const envio = Array.from({ length: 6200 }, () => ({ coletas: { data_envio: "2026-11-30" } }));
  const retorno = [{ data_entrega: "2026-11-05", valor_reforma: "10" }];
  assert.equal(calcularIndicadores(envio, retorno, [], 11, 2026).dadosEvolucao[29].coletados, 6200);
  const anual = calcularIndicadores(envio, retorno, [], 0, 2026).dadosEvolucao;
  assert.deepEqual(anual[10], { name: "11", coletados: 6200, entregues: 1 });
});

test("cadastros segregados preservam identificadores e validam empresa e ano",()=>{
  const pneus=prepararCadastrosEscopo("pneus","empresa;fogo;dot;vida\n027;00001;0010;NOVO","027");
  assert.deepEqual(pneus,[{registro:{empresa:"027",fogo:"00001",dot:"0010",vida:"NOVO"},erros:[]}]);
  const carros=prepararCadastrosEscopo("carros","empresa;prefixo;ano\n027;00002;2020","027");
  assert.deepEqual(carros,[{registro:{prefixo:"00002",ano:"2020",empresa:"027"},erros:[]}]);
  assert.ok(prepararCadastrosEscopo("carros","empresa;prefixo;ano\n027;00002;1800","027")[0].erros.length);
  assert.ok(prepararCadastrosEscopo("pneus","empresa;fogo\n27;00001","027")[0].erros.length);
  assert.throws(()=>prepararCadastrosEscopo("pneus","empresa;fogo;uid\n027;00001;outro","027"));
});

test("importações segregadas de medições e notas validam tipos e valores",async()=>{
 const {hojeOperacional}=await import("../src/services/estornosEscopo.js");
 const dia=hojeOperacional();
 const sulco=prepararCSVImportacaoEscopo("sulco","empresa;fogo;prefixo;posicao;data;mm\n027;0001;009;DD;"+dia+";7,5","027");
 assert.deepEqual(sulco,[{registro:{empresa:"027",fogo:"0001",prefixo:"009",posicao:"DD",data:dia,mm:"7.500"},erros:[]}]);
 const cal=prepararCSVImportacaoEscopo("calibragem","empresa;fogo;prefixo;posicao;data;antes;depois\n027;0001;009;DD;"+dia+";90;100","027");
 assert.equal(cal[0].erros.length,0);
 const header="numero;emissao;empresa;fornecedor;categoria;descricao;quantidade;unitario;total;condicao;vencimento;serie";
 const row="0001;"+dia+";027;Fornecedor;Material;Item;2;10,50;21,00;Prazo;2099-01-01;01";
 assert.equal(prepararCSVImportacaoEscopo("notas",header+"\n"+row,"027")[0].erros.length,0);
 assert.match(prepararCSVImportacaoEscopo("notas",header+"\n"+row.replace(";21,00;",";20,00;"),"027")[0].erros.join(),/Total divergente/);
 assert.deepEqual(tiposImportacaoEscopo("financeiro"),["notas"]);
 assert.deepEqual(tiposImportacaoEscopo("consulta"),[]);
 assert.throws(()=>prepararCSVImportacaoEscopo("notas",header+";garagem\n"+row+";Outra","027"));
 assert.match(prepararLinhasImportacaoEscopo("carros",[["empresa","prefixo"],[formula,"009"]],"027")[0].erros.join(),/fórmulas/);
});
test("XLSX preserva identificadores formatados e rejeita fórmulas",async()=>{
 const excel=await import("exceljs");
 const Workbook=excel.Workbook??excel.default?.Workbook;
 assert.equal(typeof Workbook,"function");
 const wb=new Workbook(),ws=wb.addWorksheet("Cadastros");
 ws.addRow(["empresa","fogo","dot"]);
 ws.addRow([27,1,10]);
 ws.getCell("A2").numFmt="000";ws.getCell("B2").numFmt="00000";ws.getCell("C2").numFmt="0000";
 ws.addRow(["027",{formula:"1+1",result:2},"0010"]);
 const bytes=await wb.xlsx.writeBuffer();
 const abas=await lerAbasImportacaoEscopo({name:"cadastros.xlsx",size:bytes.byteLength,arrayBuffer:async()=>bytes});
 const r=prepararLinhasImportacaoEscopo("pneus",abas[0].linhas,"027");
 assert.deepEqual(r[0],{registro:{empresa:"027",fogo:"00001",dot:"0010"},erros:[]});
 assert.match(r[1].erros.join(),/fórmulas/);
});
