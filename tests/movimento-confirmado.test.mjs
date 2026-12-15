import test from "node:test";
import assert from "node:assert/strict";
import {montarMovimento} from "../src/services/movimentoConfirmado.js";
const p={Emp:"027","Nr Pneu":"0001"}, f={tipo:"instalacao",carro:"uuid",posicao:"DD",observacao:"Verificado",confirmado:true};
test("preserva identidade e exige confirmação física",()=>{
 assert.equal(montarMovimento(p,f).p_fogo,"0001");
 assert.throws(()=>montarMovimento(p,{...f,confirmado:false}));
 assert.throws(()=>montarMovimento(p,{...f,observacao:" "}));
});
test("retirada exige garagem e sulco exige número válido",()=>{
 assert.throws(()=>montarMovimento(p,{...f,tipo:"retirada",garagem:""}));
 assert.equal(montarMovimento(p,{...f,tipo:"retirada",garagem:"1"}).p_garagem,1);
 for(const mm of ["","-1","7.0001","Infinity"])assert.throws(()=>montarMovimento(p,{...f,tipo:"sulco",mm}));
 assert.equal(montarMovimento(p,{...f,tipo:"sulco",mm:"0"}).p_mm,0);
});
