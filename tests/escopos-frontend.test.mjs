import assert from "node:assert/strict";
import test from "node:test";
import { chaveEscopo, validarVinculos, escopoSelecionado, obterVinculos, consultarEscopo, alterarVinculoEscopo, podeEditarVinculo } from "../src/services/escopos.js";
import { criarClienteEscoposDemo, criarAmbienteEscoposDemo, perfisDemo, usuarioDemo } from "../src/preview/escoposDemo.js";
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
   assert.equal((await consultarEscopo(c,chave("027",1),"usuarios")).length,7);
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
test("falhas não viram resultados vazios e simulador recusa RPC de escrita incompleta",async()=>{
 const c=criarClienteEscoposDemo("administrador");
 assert.ok((await c.rpc("alterar_vinculo_frota_escopo",{p_empresa:"027",p_garagem_id:1})).error);
 await assert.rejects(consultarEscopo(c,chave("027",1),"toString"));
 await assert.rejects(consultarEscopo({rpc:async()=>({data:null,error:{code:"42501"}})},chave("027",1),"usuarios"));
});

const id = n => "10000000-0000-4000-8000-" + String(n).padStart(12,"0");
const par = chave("027",1);
const pedido = { id:id(1), usuario:usuarioDemo("operador"), perfil:"financeiro", ativo:true, revisao:1, motivo:"Revisão de acesso" };
test("admin altera perfil, registra uma ação e a identidade passa a ter outro acesso", async()=>{
 const ambiente=criarAmbienteEscoposDemo();
 const a=ambiente.criarCliente("administrador");
 const o=ambiente.criarCliente("operador");
 assert.equal(await alterarVinculoEscopo(a,par,pedido),2);
 assert.equal(await alterarVinculoEscopo(a,par,pedido),2);
 assert.equal((await consultarEscopo(a,par,"auditoria")).length,2);
 await assert.rejects(consultarEscopo(o,par,"pneus"));
 assert.equal((await consultarEscopo(o,par,"financeiro")).aberto,1200);
 assert.equal((await consultarEscopo(o,chave("27",1),"pneus"))[0].empresa,"27");
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,id:id(2),perfil:"consulta"}));
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,perfil:"consulta"}));
 assert.equal(await alterarVinculoEscopo(a,par,{...pedido,id:id(3),ativo:false,revisao:2}),3);
 assert.equal(escopoSelecionado(await obterVinculos(o),par),null);
 await assert.rejects(consultarEscopo(o,par,"financeiro"));
 assert.ok(escopoSelecionado(await obterVinculos(o),chave("027",2)));
});
test("atribuição de conta habilitada, proteção administrativa e revogação legada",async()=>{
 const a=criarClienteEscoposDemo("administrador");
 const linhas=await consultarEscopo(a,par,"usuarios");
 const nova=linhas.find(r=>r.revisao===0);
 const legado=linhas.find(r=>!r.habilitado);
 const eu=usuarioDemo("administrador");
 assert.equal(podeEditarVinculo(eu,linhas.find(r=>r.usuario===eu)),false);
 assert.equal(podeEditarVinculo(eu,nova),true);
 assert.equal(await alterarVinculoEscopo(a,par,{...pedido,id:id(4),usuario:nova.usuario,revisao:0,perfil:"consulta"}),1);
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,id:id(5),usuario:eu}));
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,id:id(6),perfil:"administrador"}));
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,id:id(7),usuario:legado.usuario}));
 assert.equal(await alterarVinculoEscopo(a,par,{...pedido,id:id(8),usuario:legado.usuario,perfil:legado.perfil,ativo:false}),2);
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,id:id(9),usuario:legado.usuario,perfil:legado.perfil,revisao:2}));
 await assert.rejects(alterarVinculoEscopo(a,chave("027",2),pedido));
 await assert.rejects(alterarVinculoEscopo(criarClienteEscoposDemo("operador"),par,pedido));
 await assert.rejects(alterarVinculoEscopo(a,par,{...pedido,motivo:" "}));
 assert.equal((await consultarEscopo(a,par,"usuarios")).find(r=>r.usuario===nova.usuario).perfil,"consulta");
});
