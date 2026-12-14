import { prepararCadastrosEscopo } from "../src/services/logisticaEscopo.js";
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
