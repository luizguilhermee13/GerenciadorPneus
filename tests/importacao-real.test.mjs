import test from "node:test";
import assert from "node:assert/strict";
import {lerCSV,sugerir,validarLinhas,esquemas} from "../src/services/importacao.js";
import {textoSeguro} from "../src/services/valores.js";
test("CSV preserva zeros, aspas e medida original",()=>{
 const [cab,...linhas]=lerCSV('\ufeffEmp;Nr. Pneu;Marca;Medida\r\n027;00031;"Marca; A";275/80R22.5');
 const mapa=Object.fromEntries(["empresa","fogo","marca","medida"].map(k=>[k,sugerir(k,cab)]));
 const [r]=validarLinhas("pneus",linhas,mapa,"2026-12-15");
 assert.deepEqual(r.erros,[]);assert.equal(r.registro.empresa,"027");assert.equal(r.registro.fogo,"00031");assert.equal(r.registro.medida,"275/80R22.5");
});
test("duplicados e fórmulas são rejeitados",()=>{
 const r=validarLinhas("pneus",[["27","001"],["27","001"],["27","=1+1"]],{empresa:0,fogo:1},"2026-12-15");
 assert.equal(r[0].erros.length,0);assert.ok(r[1].erros.length);assert.ok(r[2].erros.length);
 assert.throws(()=>lerCSV('a;b\n"sem fechamento'));
 assert.deepEqual(Object.keys(esquemas),["pneus","carros","notas"]);
});
test("exportação neutraliza fórmula",()=>{assert.equal(textoSeguro(" =1+1"),"' =1+1");assert.equal(textoSeguro("0001"),"0001");});
