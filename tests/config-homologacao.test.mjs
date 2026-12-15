import assert from "node:assert/strict";
import test from "node:test";
import {validarConfigHomologacao} from "../src/services/configHomologacao.js";
const ref="h".repeat(20),chave="sb_publishable_canario_sem_acesso";
const valido={ref,url:"https://"+ref+".supabase.co",chave,autorizada:"sim"};
test("homologação exige configuração explícita e domínio exato",()=>{
 assert.deepEqual(validarConfigHomologacao(valido),{ref,url:valido.url,chave});
 for(const p of [{},{...valido,autorizada:"nao"},{...valido,url:valido.url+"/"},{...valido,url:"https://"+ref+".supabase.co.example.org"},{...valido,url:"http://"+ref+".supabase.co"},{...valido,url:"https://ghbbleysmtkwuwuoiexq.supabase.co"},{...valido,vercel:true},{...valido,chave:"sb_secret_canario"},{...valido,chave:"jwt-falso"},{...valido,ref:"ghbbleysmtkwuwuoiexq",url:"https://ghbbleysmtkwuwuoiexq.supabase.co"}])assert.throws(()=>validarConfigHomologacao(p));
});

import {confirmarIdentidadeHomologacao} from "../src/services/identidadeHomologacao.js";
const sessao={user:{id:"usuario-teste"},access_token:"token-sintetico"};
test("identidade confirmada somente pelo servidor e pelo token da sessão",async()=>{
 const auth={getUser:async token=>{assert.equal(token,sessao.access_token);return {data:{user:{id:sessao.user.id,is_anonymous:false}},error:null};}};
 assert.equal(await confirmarIdentidadeHomologacao(auth,sessao),sessao.user.id);
});
test("identidade ausente, divergente, anônima ou resposta inválida não libera acesso",async()=>{
 for(const resposta of [null,{}, {data:null}, {data:{user:null}}, {data:{user:{id:"outro",is_anonymous:false}}}, {data:{user:{id:sessao.user.id,is_anonymous:true}}}, {data:{user:{id:sessao.user.id}}}, {data:{user:{id:sessao.user.id,is_anonymous:false}},error:new Error("negado")}]) {
  assert.equal(await confirmarIdentidadeHomologacao({getUser:async()=>resposta},sessao),null);
 }
 assert.equal(await confirmarIdentidadeHomologacao({getUser:async()=>{throw Error("rede");}},sessao),null);
});
test("sessão incompleta não consulta o servidor",async()=>{
 let chamadas=0;
 const auth={getUser:async()=>{chamadas++;}};
 for(const s of [null,{}, {user:{id:""},access_token:"token"}, {user:{id:"usuario"},access_token:" "}, {user:{},access_token:"token"}]) assert.equal(await confirmarIdentidadeHomologacao(auth,s),null);
 assert.equal(chamadas,0);
});
