import assert from "node:assert/strict";
import test from "node:test";
import { chaveEscopo, validarVinculos, escopoSelecionado, obterVinculos, consultarEscopo } from "../src/services/escopos.js";
import { criarClienteEscoposDemo, perfisDemo } from "../src/preview/escoposDemo.js";
const chave = (empresa, garagem_id) => chaveEscopo({ empresa, garagem_id });
test("vínculos não misturam empresa, garagem ou perfil", async () => {
 const c = criarClienteEscoposDemo("operador");
 const v = await obterVinculos(c);
 assert.equal(escopoSelecionado(v, chave("027", 1)).perfil, "operador");
 assert.equal(escopoSelecionado(v, chave("027", 2)).perfil, "consulta");
 assert.equal(escopoSelecionado(v, chave("27", 1)).perfil, "consulta");
 assert.equal(escopoSelecionado(v, chave("27", 2)), null);
 assert.throws(() => validarVinculos([...v, v[0]]));
 assert.throws(() => validarVinculos([{...v[0], empresa: 27}]));
 assert.throws(() => validarVinculos([{...v[0], perfil:"toString"}]));
});
test("consultas segregam os cinco perfis e não misturam empresas com mesmo fogo", async () => {
 for (const p of perfisDemo) {
  const c = criarClienteEscoposDemo(p);
  if (["consulta","operador","supervisor"].includes(p)) {
   const a = await consultarEscopo(c,chave("027",1),"pneus");
   const b = await consultarEscopo(c,chave("27",1),"pneus");
   assert.equal(a[0].fogo,b[0].fogo);
   assert.equal(a[0].empresa,"027");
   assert.equal(b[0].empresa,"27");
  } else await assert.rejects(consultarEscopo(c,chave("027",1),"pneus"));
  if (p==="financeiro") assert.equal((await consultarEscopo(c,chave("027",1),"financeiro")).aberto,1200);
  else await assert.rejects(consultarEscopo(c,chave("027",1),"financeiro"));
  if(p==="administrador") {
   assert.equal((await consultarEscopo(c,chave("027",1),"usuarios")).length,5);
   assert.equal((await consultarEscopo(c,chave("027",1),"auditoria")).length,1);
  } else await assert.rejects(consultarEscopo(c,chave("027",1),"auditoria"));
  await assert.rejects(consultarEscopo(c,chave("27",2),"pneus"));
 }
});
test("revalida vínculo, não chama RPC de dados após revogação", async () => {
 const real=criarClienteEscoposDemo("operador"); let revogado=false; let chamadas=0;
 const c={rpc(n,a){if(n==="meus_vinculos_frota"&&revogado)return Promise.resolve({data:[],error:null}); if(n!=="meus_vinculos_frota") chamadas++; return real.rpc(n,a)}};
 await consultarEscopo(c,chave("027",1),"pneus");
 revogado=true;
 await assert.rejects(consultarEscopo(c,chave("027",1),"pneus"));
 assert.equal(chamadas,1);
});
test("falhas não viram resultados vazios e simulador recusa RPC de escrita",async()=>{
 const c=criarClienteEscoposDemo("administrador");
 assert.ok((await c.rpc("alterar_vinculo_frota_escopo",{p_empresa:"027",p_garagem_id:1})).error);
 await assert.rejects(consultarEscopo(c,chave("027",1),"toString"));
 await assert.rejects(consultarEscopo({rpc:async()=>({data:null,error:{code:"42501"}})},chave("027",1),"usuarios"));
});
