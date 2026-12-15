import test from "node:test";
import assert from "node:assert/strict";
import { montarConferencia,salvarConferencia } from "../src/services/conferenciaEscopo.js";
const e={empresa:"027",garagem:null,medida:"275",sistema:"12"};
test("preserva escopo sem garagem e zeros da empresa",()=>assert.deepEqual(montarConferencia(e,"12",""),{empresa:"027",garagem:null,medida:"275",sistema:12,fisico:12,observacao:""}));
test("rejeita valores inválidos e divergência sem justificativa",()=>{
 for(const n of ["","-1","1.5","Infinity","2147483648"])assert.throws(()=>montarConferencia(e,n,"x"));
 assert.throws(()=>montarConferencia(e,"11"," "));
 assert.equal(montarConferencia(e,"0","falta").fisico,0);
});
test("confirma reenvio somente com conteúdo idêntico",async()=>{
 const registro=montarConferencia(e,"12","");
 const cliente={from:()=>({insert:()=>({select:()=>({single:async()=>({error:new Error("falha")})})}),select:()=>({eq:()=>({maybeSingle:async()=>({data:{id:"p",...registro}})})})})};
 assert.equal(await salvarConferencia(cliente,"p",registro),"p");
 await assert.rejects(salvarConferencia(cliente,"p",{...registro,fisico:11}));
});
