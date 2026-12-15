import assert from "node:assert/strict";
import test from "node:test";
import { montarRegistroFrota, mesmoRegistro, salvarRegistroFrota } from "../src/services/registrosFrota.js";
test("preserva zeros de identificadores e normaliza pressão",()=>{
 assert.deepEqual(montarRegistroFrota("calibragem",{empresa:" 027 ",numero_fogo:"00123",pressao:"100.5"}),{tipo:"calibragem",observacao:null,empresa:"027",numero_fogo:"00123",pressao:100.5});
});
test("rejeita pressão, km e tipos inválidos",()=>{
 for(const pressao of ["","0","-1","Infinity","abc"]) assert.throws(()=>montarRegistroFrota("calibragem",{empresa:"27",numero_fogo:"1",pressao}));
 for(const odometro of ["","-1","1.2","Infinity","9007199254740992"]) assert.throws(()=>montarRegistroFrota("controle-km",{carro:"0001",odometro}));
 assert.throws(()=>montarRegistroFrota("movimentacoes",{}));
 assert.throws(()=>montarRegistroFrota("controle-km",{carro:"1",odometro:"0",observacao:"x".repeat(501)}));
 assert.equal(montarRegistroFrota("controle-km",{carro:"0001",odometro:"0"}).carro,"0001");
});
test("confirma reenvio apenas com conteúdo idêntico",async()=>{
 const registro=montarRegistroFrota("controle-km",{carro:"0001",odometro:"0"});
 const id="pedido";
 const cliente={from:()=>({insert:()=>({select:()=>({single:async()=>({error:{code:"23505"}})})}),select:()=>({eq:()=>({maybeSingle:async()=>({data:{id,...registro}})})})})};
 assert.equal(await salvarRegistroFrota(cliente,id,registro),id);
 assert.equal(mesmoRegistro({...registro,odometro:null},registro),false);
 await assert.rejects(salvarRegistroFrota(cliente,id,{...registro,odometro:1}));
});
test("confirma inserção e propaga falhas",async()=>{
 const registro=montarRegistroFrota("controle-km",{carro:"0001",odometro:"10"});
 const cliente=resultado=>({from:()=>({insert:()=>({select:()=>({single:async()=>resultado})})})});
 assert.equal(await salvarRegistroFrota(cliente({data:{id:"id"}}),"id",registro),"id");
 await assert.rejects(salvarRegistroFrota(cliente({error:new Error("negado")}),"id",registro),/negado/);
});
