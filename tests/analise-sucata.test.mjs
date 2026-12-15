import test from "node:test";
import assert from "node:assert/strict";
import {identidadePneu,textoAnalise,motivoBloqueio} from "../src/services/analiseSucata.js";
test("identidade preserva zeros",()=>assert.deepEqual(identidadePneu(" 027 ","0001"),{empresa:"027",fogo:"0001"}));
test("rejeita identidade incompleta e justificativa vazia",()=>{
 assert.throws(()=>identidadePneu("","1"));
 assert.throws(()=>textoAnalise(" "));
 assert.throws(()=>textoAnalise("x".repeat(501)));
 assert.equal(textoAnalise(" motivo "),"motivo");
});
test("bloqueios conservadores",()=>{
 assert.ok(motivoBloqueio({posicao:null},0,0));
 assert.ok(motivoBloqueio({posicao:"DD"},0,0));
 assert.ok(motivoBloqueio({posicao:"ESTOQUE",status_pneu:"SUCATA"},0,0));
 assert.ok(motivoBloqueio({posicao:"ESTOQUE"},1,0));
 assert.ok(motivoBloqueio({posicao:"ESTOQUE"},0,1));
 assert.equal(motivoBloqueio({posicao:" estoque "},0,0),"");
});
