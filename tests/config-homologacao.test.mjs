import assert from "node:assert/strict";
import test from "node:test";
import {validarConfigHomologacao} from "../src/services/configHomologacao.js";
const ref="h".repeat(20),chave="sb_publishable_canario_sem_acesso";
const valido={ref,url:"https://"+ref+".supabase.co",chave,autorizada:"sim"};
test("homologação exige configuração explícita e domínio exato",()=>{
 assert.deepEqual(validarConfigHomologacao(valido),{ref,url:valido.url,chave});
 for(const p of [{},{...valido,autorizada:"nao"},{...valido,url:valido.url+"/"},{...valido,url:"https://"+ref+".supabase.co.example.org"},{...valido,url:"http://"+ref+".supabase.co"},{...valido,url:"https://ghbbleysmtkwuwuoiexq.supabase.co"},{...valido,vercel:true},{...valido,chave:"sb_secret_canario"},{...valido,chave:"jwt-falso"},{...valido,ref:"ghbbleysmtkwuwuoiexq",url:"https://ghbbleysmtkwuwuoiexq.supabase.co"}])assert.throws(()=>validarConfigHomologacao(p));
});
