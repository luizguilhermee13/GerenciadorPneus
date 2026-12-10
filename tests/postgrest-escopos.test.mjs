import assert from "node:assert/strict";
import test from "node:test";
import { createHmac,randomUUID } from "node:crypto";
import { setTimeout as esperar } from "node:timers/promises";
import { Buffer } from "node:buffer";
import process from "node:process";
import { obterVinculos,consultarEscopo,alterarVinculoEscopo,chaveEscopo } from "../src/services/escopos.js";
import { consultarEstornosDemo,pagarParcelaEscopo,solicitarEstornoEscopo,decidirEstornoEscopo,hojeOperacional } from "../src/services/estornosEscopo.js";

import { decidirSucataEscopo,consultarSucatasDemo } from "../src/services/sucatasEscopo.js";
import { solicitarCorrecaoEscopo,decidirCorrecaoEscopo,consultarCorrecoesDemo,consultarMedicoesEscopo } from "../src/services/correcoesEscopo.js";
import { solicitarAjusteEscopo,decidirAjusteEscopo,consultarAjustesDemo,listarAjustesEscopo } from "../src/services/ajustesEscopo.js";

// Testa a Data API real do PostgREST com JWTs sintéticos, sem Auth hospedado.
const base=process.env.FROTA_HTTP_TEST_URL;
const secret=process.env.FROTA_HTTP_JWT_SECRET;
assert.equal(base,"http://127.0.0.1:33001");
assert.ok(secret&&/^[a-f0-9]{64}$/.test(secret),"Segredo exclusivo do teste obrigatório.");
const id=(n)=>"a6950000-0000-4000-8000-"+String(n).padStart(12,"0");
const fin=(n)=>"a6960000-0000-4000-8000-"+String(n).padStart(12,"0");
const par={p_empresa:"027",p_garagem_id:99501};
const chave=chaveEscopo({empresa:"027",garagem_id:99501});
const outra=chaveEscopo({empresa:"27",garagem_id:99501});
const chaveFin=chaveEscopo({empresa:"027",garagem_id:99601});
const b64=x=>Buffer.from(JSON.stringify(x)).toString("base64url");
function jwt(sub,extras={}){
  const body=b64({role:"authenticated",sub,exp:Math.floor(Date.now()/1000)+600,
    app_metadata:{frota_operador:true},user_metadata:{frota_perfil:"administrador"},...extras});
  const h=b64({alg:"HS256",typ:"JWT"})+"."+body;
  return h+"."+createHmac("sha256",secret).update(h).digest("base64url");
}
async function http(path,token,{method="GET",body,headers={}}={}){
  const res=await fetch(base+path,{method,headers:{...(token?{Authorization:"Bearer "+token}:{}),
    ...(body===undefined?{}:{"Content-Type":"application/json"}),...headers},
    body:body===undefined?undefined:JSON.stringify(body),redirect:"error",signal:AbortSignal.timeout(10000)});
  const texto=await res.text();
  let data=null;
  if(texto){try{data=JSON.parse(texto);}catch{data=texto;}}
  return {status:res.status,data,error:res.ok?null:data};
}
const rpc=(token,nome,args={})=>http("/rpc/"+nome,token,{method:"POST",body:args});
const cliente=token=>({rpc:(nome,args)=>rpc(token,nome,args)});
const ok=r=>{assert.ok(r.status>=200&&r.status<300,"HTTP "+r.status+": "+JSON.stringify(r.error));return r.data;};
const negado=r=>{assert.ok([401,403,404].includes(r.status),"Esperava negação HTTP, recebeu "+r.status);};
async function pronto(token){
  for(let i=0;i<60;i++){
    try{const r=await rpc(token,"meus_vinculos_frota");if(r.status===200)return;}catch{/* API iniciando */}
    await esperar(500);
  }
  throw Error("PostgREST não respondeu à consulta autenticada de prontidão.");
}

test("Data API: JWT, contratos reais, operações, estorno e revogação",{timeout:180000},async()=>{
  const op=jwt(id(1)),sup=jwt(id(2)),adm=jwt(id(6)),sem=jwt("a6990000-0000-4000-8000-000000000099");
  const f1=jwt(fin(1)),f2=jwt(fin(6));
  await pronto(op);
  // Autenticação da camada HTTP: não aceitar assinatura inválida ou expirada.
  const partes=op.split(".");
  partes[2]=Buffer.alloc(32).toString("base64url");
  assert.equal((await rpc(partes.join("."),"meus_vinculos_frota")).status,401);
  assert.equal((await rpc(jwt(id(1),{exp:Math.floor(Date.now()/1000)-3600}),"meus_vinculos_frota")).status,401);
  negado(await http("/pneus?select=uid",null));
  negado(await rpc(null,"relatorio_pneus_escopo",par));
  negado(await rpc(op,"dashboard_pneus_real_v3"));
  assert.equal((await http("/vinculos?select=usuario",op,{headers:{"Accept-Profile":"frota_acesso"}})).status,406);

  const vinculos=await obterVinculos(cliente(op));
  assert.ok(vinculos.some(v=>v.empresa==="027"&&v.garagem_id===99501&&v.perfil==="operador"));
  assert.ok(vinculos.some(v=>v.garagem_id===99502));
  const pneus=await consultarEscopo(cliente(op),chave,"pneus");
  assert.ok(pneus.some(p=>p.uid==="e6-sc-A"&&p.situacao==="SUCATA"));
  assert.ok(pneus.every(p=>p.empresa==="027"&&p.garagem_id===99501));
  assert.deepEqual(ok(await rpc(op,"relatorio_pneus_escopo",{...par,p_empresa:"27"})),[]);
  assert.deepEqual(ok(await rpc(sem,"relatorio_pneus_escopo",par)),[]);
  assert.deepEqual(await obterVinculos(cliente(sem)),[]);
  await assert.rejects(consultarEscopo(cliente(op),outra,"pneus"));
  negado(await http("/pneus?uid=eq.e6-sc-A",op,{method:"PATCH",body:{status_pneu:null}}));
  negado(await http("/pneu_sucatas?select=foto_url",op));
  negado(await rpc(op,"consultar_auditoria_frota_escopo",par));
  const auditoria=await consultarEscopo(cliente(adm),chave,"auditoria");
  assert.ok(auditoria.some(a=>a.modulo==="sucata"));
  await assert.rejects(consultarEscopo(cliente(adm),chave,"pneus"));
  const bloqueioFin=await rpc(sup,"resumo_financeiro_escopo",{p_empresa:"027",p_garagem_id:99601});
  if(bloqueioFin.status===200)assert.equal(bloqueioFin.data,null);else negado(bloqueioFin);

  // Reutiliza adaptadores de escrita do aplicativo com respostas HTTP reais.
  const financeiro=await consultarEscopo(cliente(f1),chaveFin,"financeiro");
  assert.deepEqual(financeiro,{mes:100,aberto:100});
  const parcelas=ok(await rpc(f1,"relatorio_parcelas_escopo",{p_empresa:"027",p_garagem_id:99601}));
  const parcela=parcelas.find(p=>p.nota_id==="a6960000-0000-4000-8000-000000000031");
  assert.ok(parcela);
  const pagamento=randomUUID();
  await pagarParcelaEscopo(cliente(f1),chaveFin,{id:pagamento,parcela:parcela.parcela_id,data:hojeOperacional()});
  const ativos=ok(await rpc(f1,"listar_pagamentos_ativos_escopo",{p_empresa:"027",p_garagem_id:99601}));
  assert.ok(ativos.some(p=>p.pagamento_id===pagamento));
  // A projeção da fila exclusiva do simulador não deve existir na API real.
  await assert.rejects(consultarEstornosDemo(cliente(f1),chaveFin));
  const estorno=randomUUID();
  await solicitarEstornoEscopo(cliente(f1),chaveFin,{id:estorno,pagamento,motivo:"Ensaio HTTP"});
  await assert.rejects(decidirEstornoEscopo(cliente(f1),chaveFin,{id:estorno,aprovar:true,justificativa:"Conferido"}));
  await decidirEstornoEscopo(cliente(f2),chaveFin,{id:estorno,aprovar:true,justificativa:"Conferido"});
  assert.deepEqual(await consultarEscopo(cliente(f1),chaveFin,"financeiro"),{mes:100,aberto:100});


  // Sucata: identidade da ficha, cancelamento, aprovação independente e baixa.
  const op2=jwt(id(4));
  const pedidoSucata={id:randomUUID(),fogo:"99504",acao:"analise",observacao:"Inspeção HTTP"};
  const ficha=await decidirSucataEscopo(cliente(op),chave,pedidoSucata);
  assert.equal(await decidirSucataEscopo(cliente(op),chave,pedidoSucata),ficha);
  await assert.rejects(decidirSucataEscopo(cliente(op2),chave,{...pedidoSucata,id:randomUUID()}));
  const cancelar={id:randomUUID(),fogo:"99504",acao:"cancelar",ficha,observacao:"Revisar inspeção"};
  await assert.rejects(decidirSucataEscopo(cliente(op2),chave,cancelar));
  await decidirSucataEscopo(cliente(op),chave,cancelar);
  const nova=await decidirSucataEscopo(cliente(op),chave,{...pedidoSucata,id:randomUUID()});
  assert.notEqual(nova,ficha);
  const aprovar={id:randomUUID(),fogo:"99504",acao:"aprovar",ficha:nova,motivo:"E6-A",observacao:"Conferido"};
  await assert.rejects(decidirSucataEscopo(cliente(op),chave,aprovar));
  await assert.rejects(decidirSucataEscopo(cliente(sup),chave,{...aprovar,ficha}));
  await decidirSucataEscopo(cliente(sup),chave,aprovar);
  const baixa={id:randomUUID(),fogo:"99504",acao:"baixar",ficha:nova,observacao:"Baixa HTTP"};
  await decidirSucataEscopo(cliente(op),chave,baixa);
  assert.equal(await decidirSucataEscopo(cliente(op),chave,baixa),nova);
  const fichas=ok(await http("/pneu_sucatas?select=id,fogo,estado,criado_por,aprovado_por,baixado_por&id=in.("+ficha+","+nova+")",op));
  assert.equal(fichas.length,2);
  assert.equal(fichas.find(f=>f.id===ficha).estado,"cancelado");
  assert.deepEqual(fichas.find(f=>f.id===nova),{id:nova,fogo:"99504",estado:"baixado",criado_por:id(1),aprovado_por:id(2),baixado_por:id(1)});
  assert.equal((await consultarEscopo(cliente(op),chave,"pneus")).find(p=>p.fogo==="99504").situacao,"SUCATA");
  await assert.rejects(consultarSucatasDemo(cliente(op),chave));

  // Calibragem: criar evento real pela API e usar o adaptador da aplicação.
  const evento=ok(await rpc(op,"registrar_operacao_pneu_escopo",{...par,p_fogo:"99502",p_tipo:"calibragem",
    p_carro:id(11),p_posicao:"DD",p_dados:{antes:90,depois:100},p_observacao:null}));
  const correcao={id:randomUUID(),evento,tipo:"calibragem",dados:{antes:92,depois:101},motivo:"Conferência HTTP"};
  await solicitarCorrecaoEscopo(cliente(op),chave,correcao);
  await solicitarCorrecaoEscopo(cliente(op),chave,correcao);
  await assert.rejects(solicitarCorrecaoEscopo(cliente(op2),chave,{...correcao,id:randomUUID()}));
  const decisao={id:correcao.id,aprovar:true,justificativa:"Conferido"};
  await assert.rejects(decidirCorrecaoEscopo(cliente(op),chave,decisao));
  const outraDecisao=await rpc(sup,"decidir_correcao_medicao_escopo",{p_id:correcao.id,p_empresa:"27",p_garagem_id:99501,p_aprovar:true,p_justificativa:"Conferido"});
  negado(outraDecisao);
  await decidirCorrecaoEscopo(cliente(sup),chave,decisao);
  await decidirCorrecaoEscopo(cliente(sup),chave,decisao);
  const historico=await consultarMedicoesEscopo(cliente(op),chave);
  const corrigida=historico.find(m=>m.evento_id===evento);
  assert.ok(corrigida);
  assert.equal(corrigida.correcao_id,correcao.id);
  assert.equal(corrigida.dados_originais.antes,90);
  assert.equal(corrigida.dados_originais.depois,100);
  assert.equal(corrigida.dados_efetivos.antes,92);
  assert.equal(corrigida.dados_efetivos.depois,101);
  assert.deepEqual(ok(await rpc(sem,"medicoes_corrigidas_escopo",par)),[]);
  await assert.rejects(consultarMedicoesEscopo(cliente(op),outra));
  await assert.rejects(consultarCorrecoesDemo(cliente(op),chave));

  // Ajuste: nova conferência após a corrida anterior ter alterado o saldo.
  const ajId=n=>"a6920000-0000-4000-8000-"+String(n).padStart(12,"0");
  const ajOp=jwt(ajId(1)),ajOutro=jwt(ajId(5)),ajSup=jwt(ajId(2)),ajConsulta=jwt(ajId(4));
  const parAj={p_empresa:"027",p_garagem_id:99201},chaveAj=chaveEscopo({empresa:"027",garagem_id:99201});
  const estArgs={...parAj,p_local:"Estoque",p_medida:"275/80R22,5"};
  const saldo=ok(await rpc(ajOp,"estimar_estoque_escopo",estArgs));
  assert.equal(saldo.find(s=>s.categoria==="Novos").sistema,1);
  const conferencia=randomUUID();
  assert.equal(ok(await rpc(ajOp,"registrar_conferencia_estoque_escopo",{...estArgs,p_id:conferencia,p_observacao:"Conferência HTTP",
    p_linhas:saldo.map(s=>({...s,fisico:s.categoria==="Novos"?0:s.sistema}))})),conferencia);
  const ajuste={id:randomUUID(),conferencia,fogo:"99202",origem:"Estoque",destino:"E6 Prateleira",motivo:"Conferência HTTP"};
  await solicitarAjusteEscopo(cliente(ajOp),chaveAj,ajuste);
  await solicitarAjusteEscopo(cliente(ajOp),chaveAj,ajuste);
  assert.ok((await listarAjustesEscopo(cliente(ajOp),chaveAj)).some(r=>r.id===ajuste.id&&r.estado==="pendente"));
  assert.ok(!(await listarAjustesEscopo(cliente(ajOutro),chaveAj)).some(r=>r.id===ajuste.id));
  await assert.rejects(listarAjustesEscopo(cliente(ajConsulta),chaveAj));
  const decidir={id:ajuste.id,aprovar:true,justificativa:"Conferido"};
  await assert.rejects(decidirAjusteEscopo(cliente(ajOp),chaveAj,decidir));
  await decidirAjusteEscopo(cliente(ajSup),chaveAj,decidir);
  await decidirAjusteEscopo(cliente(ajSup),chaveAj,decidir);
  const ajustado=(await listarAjustesEscopo(cliente(ajSup),chaveAj)).find(r=>r.id===ajuste.id);
  assert.equal(ajustado.estado,"aprovado");
  assert.equal(ajustado.depois.localizacao,"E6 PRATELEIRA");
  const pneuAjustado=(await consultarEscopo(cliente(ajOp),chaveAj,"pneus")).find(p=>p.fogo==="99202");
  assert.equal(pneuAjustado.localizacao,"E6 PRATELEIRA");
  assert.equal(pneuAjustado.posicao,null);
  assert.equal(ok(await rpc(ajOp,"estimar_estoque_escopo",estArgs)).find(s=>s.categoria==="Novos").sistema,0);
  await assert.rejects(consultarAjustesDemo(cliente(ajOp),chaveAj));
  console.log("Contratos HTTP operacionais: sucata, calibragem e ajustes conferidos.");

  // Revogação pela RPC administrativa, não por alteração manual do banco.
  const alvo=vinculos.find(v=>v.empresa==="027"&&v.garagem_id===99501);
  await alterarVinculoEscopo(cliente(adm),chave,{id:randomUUID(),usuario:id(1),perfil:"operador",ativo:false,revisao:alvo.revisao,motivo:"Revogação HTTP"});
  const depois=await obterVinculos(cliente(op)); // exatamente o mesmo JWT
  assert.ok(!depois.some(v=>v.empresa==="027"&&v.garagem_id===99501));
  assert.ok(depois.some(v=>v.empresa==="027"&&v.garagem_id===99502));
  assert.deepEqual(ok(await rpc(op,"relatorio_pneus_escopo",par)),[]);
  await assert.rejects(consultarEscopo(cliente(op),chave,"pneus"));
  assert.ok((await consultarEscopo(cliente(op),chaveEscopo({empresa:"027",garagem_id:99502}),"pneus")).length>0);
});
