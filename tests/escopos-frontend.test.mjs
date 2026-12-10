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

test("sucateamento: rejeição, nova ficha, aprovação e baixa com escopo e trilha",async()=>{
 const {consultarSucatasDemo,decidirSucataEscopo}=await import("../src/services/sucatasEscopo.js");
 const ambiente=criarAmbienteEscoposDemo(),o=ambiente.criarCliente("operador"),s=ambiente.criarCliente("supervisor"),a=ambiente.criarCliente("administrador"),q=ambiente.criarCliente("consulta");
 const req={id:id(101),fogo:"00001",acao:"analise",observacao:"Inspeção física"};
 const f=await decidirSucataEscopo(o,par,req);
 assert.equal(await decidirSucataEscopo(o,par,req),f);
 await assert.rejects(decidirSucataEscopo(q,par,{...req,id:id(102)}));
 await assert.rejects(decidirSucataEscopo(o,par,{...req,id:id(102),acao:"aprovar",ficha:f,motivo:"DEMO-CORTE"}));
 await assert.rejects(decidirSucataEscopo(o,par,{...req,id:id(103)}));
 assert.equal((await consultarSucatasDemo(s,par)).fichas[0].estado,"analise");
 assert.equal((await consultarSucatasDemo(s,chave("27",1))).fichas.length,0);
 await decidirSucataEscopo(s,par,{...req,id:id(104),acao:"rejeitar",ficha:f});
 assert.equal((await consultarSucatasDemo(o,par)).elegiveis.length,1);
 const f2=await decidirSucataEscopo(o,par,{...req,id:id(105)});
 assert.notEqual(f2,f);
 await assert.rejects(decidirSucataEscopo(s,par,{...req,id:id(106),acao:"aprovar",ficha:f,motivo:"DEMO-CORTE"}));
 await assert.rejects(decidirSucataEscopo(s,par,{...req,id:id(106),acao:"aprovar",ficha:f2,motivo:"OUTRO"}));
 await decidirSucataEscopo(s,par,{...req,id:id(106),acao:"aprovar",ficha:f2,motivo:"DEMO-CORTE"});
 await assert.rejects(decidirSucataEscopo(o,par,{...req,id:id(107),acao:"cancelar",ficha:f2}));
 await decidirSucataEscopo(o,par,{...req,id:id(108),acao:"baixar",ficha:f2});
 assert.equal((await consultarEscopo(q,par,"pneus"))[0].situacao,"SUCATA");
 assert.equal((await consultarSucatasDemo(q,par)).fichas.length,2);
 assert.equal((await consultarSucatasDemo(q,par)).elegiveis.length,0);
 assert.equal((await consultarEscopo(a,par,"auditoria")).filter(e=>e.modulo==="sucata").length,5);
 await assert.rejects(consultarSucatasDemo(a,par));
});
test("cancelamento e autoaprovação após troca de papel",async()=>{
 const {consultarSucatasDemo,decidirSucataEscopo}=await import("../src/services/sucatasEscopo.js");
 const ambiente=criarAmbienteEscoposDemo(),o=ambiente.criarCliente("operador"),a=ambiente.criarCliente("administrador");
 const req={id:id(201),fogo:"00001",acao:"analise",observacao:"Teste"};
 const f=await decidirSucataEscopo(o,par,req);
 await decidirSucataEscopo(o,par,{...req,id:id(202),acao:"cancelar",ficha:f});
 const f2=await decidirSucataEscopo(o,par,{...req,id:id(203)});
 await alterarVinculoEscopo(a,par,{...pedido,id:id(204),perfil:"supervisor"});
 await assert.rejects(decidirSucataEscopo(o,par,{...req,id:id(205),acao:"aprovar",ficha:f2,motivo:"DEMO-CORTE"}));
 assert.equal((await consultarSucatasDemo(o,par)).fichas.find(x=>x.id===f2).estado,"analise");
});

test("correções: sulco e calibragem preservam original, aprovação atualiza valor efetivo",async()=>{
 const {consultarCorrecoesDemo,solicitarCorrecaoEscopo,decidirCorrecaoEscopo}=await import("../src/services/correcoesEscopo.js");
 const ambiente=criarAmbienteEscoposDemo(),o=ambiente.criarCliente("operador"),s=ambiente.criarCliente("supervisor"),q=ambiente.criarCliente("consulta"),a=ambiente.criarCliente("administrador");
 const fila=await consultarCorrecoesDemo(o,par);
 assert.equal(fila.elegiveis.length,2);
 const m=fila.elegiveis.find(m=>m.tipo==="sulco");
 const req={id:id(301),evento:m.evento_id,tipo:"sulco",dados:{mm:7},motivo:"Digitação"};
 await assert.rejects(solicitarCorrecaoEscopo(o,par,{...req,dados:{mm:7,km:1}}));
 await assert.rejects(solicitarCorrecaoEscopo(q,par,req));
 assert.equal(await solicitarCorrecaoEscopo(o,par,req),req.id);
 assert.equal(await solicitarCorrecaoEscopo(o,par,req),req.id);
 await assert.rejects(solicitarCorrecaoEscopo(o,par,{...req,id:id(302)}));
 assert.equal((await consultarCorrecoesDemo(q,par)).correcoes.length,0);
 const dec={id:req.id,aprovar:true,justificativa:"Conferido"};
 await assert.rejects(decidirCorrecaoEscopo(o,par,dec));
 await assert.rejects(decidirCorrecaoEscopo(s,chave("27",1),dec));
 await decidirCorrecaoEscopo(s,par,dec);
 await decidirCorrecaoEscopo(s,par,dec);
 await assert.rejects(decidirCorrecaoEscopo(s,par,{...dec,aprovar:false}));
 const hist=(await consultarCorrecoesDemo(q,par)).medicoes.find(x=>x.evento_id===m.evento_id);
 assert.equal(hist.dados_originais.mm,8);
 assert.equal(hist.dados_efetivos.mm,7);
 assert.equal(hist.dados_efetivos.km,1000);
 assert.equal((await consultarEscopo(q,par,"pneus")).find(p=>p.fogo==="00003").sulco,7);
 const cal=fila.elegiveis.find(m=>m.tipo==="calibragem");
 const p={id:id(303),evento:cal.evento_id,tipo:"calibragem",dados:{antes:92,depois:101},motivo:"Conferência"};
 await solicitarCorrecaoEscopo(o,par,p);
 await decidirCorrecaoEscopo(s,par,{id:p.id,aprovar:false,justificativa:"Rever"});
 const novo={...p,id:id(304)};
 await solicitarCorrecaoEscopo(o,par,novo);
 await decidirCorrecaoEscopo(s,par,{id:novo.id,aprovar:true,justificativa:"Conferido"});
 const leitura=await consultarCorrecoesDemo(q,par);
 assert.equal(leitura.correcoes.length,2);
 assert.equal(leitura.medicoes.find(m=>m.evento_id===cal.evento_id).dados_efetivos.depois,101);
 assert.equal((await consultarEscopo(a,par,"auditoria")).filter(e=>e.acao.startsWith("correcao_")).length,6);
 await assert.rejects(consultarCorrecoesDemo(a,par));
});
test("medição antiga, escopo alheio e autoaprovação são bloqueados",async()=>{
 const {consultarCorrecoesDemo,solicitarCorrecaoEscopo,decidirCorrecaoEscopo}=await import("../src/services/correcoesEscopo.js");
 const ambiente=criarAmbienteEscoposDemo(),o=ambiente.criarCliente("operador"),a=ambiente.criarCliente("administrador");
 const fila=await consultarCorrecoesDemo(o,par);
 const m=fila.elegiveis.find(m=>m.tipo==="sulco");
 const antiga=fila.medicoes.find(m=>m.dados_originais.mm===9);
 const req={id:id(401),evento:m.evento_id,tipo:"sulco",dados:{mm:6},motivo:"Conferência"};
 await assert.rejects(solicitarCorrecaoEscopo(o,par,{...req,evento:antiga.evento_id}));
 await assert.rejects(solicitarCorrecaoEscopo(o,par,{...req,dados:{mm:8}}));
 await solicitarCorrecaoEscopo(o,par,req);
 await alterarVinculoEscopo(a,par,{...pedido,id:id(402),perfil:"supervisor"});
 await assert.rejects(decidirCorrecaoEscopo(o,par,{id:req.id,aprovar:true,justificativa:"Teste"}));
 assert.equal((await consultarCorrecoesDemo(o,par)).correcoes[0].estado,"pendente");
});
