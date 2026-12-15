import assert from "node:assert/strict";
import test from "node:test";
import { createHmac,randomUUID } from "node:crypto";
import { setTimeout as esperar } from "node:timers/promises";
import { Buffer } from "node:buffer";
import process from "node:process";
import { obterVinculos,consultarEscopo,alterarVinculoEscopo,chaveEscopo } from "../src/services/escopos.js";
import { consultarEstornosDemo,consultarEstornosEscopo,pagarParcelaEscopo,solicitarEstornoEscopo,decidirEstornoEscopo,hojeOperacional } from "../src/services/estornosEscopo.js";

import { decidirSucataEscopo,consultarSucatasDemo,consultarSucatasEscopo } from "../src/services/sucatasEscopo.js";
import { solicitarCorrecaoEscopo,decidirCorrecaoEscopo,consultarCorrecoesDemo,consultarMedicoesEscopo,consultarCorrecoesEscopo } from "../src/services/correcoesEscopo.js";
import { solicitarAjusteEscopo,decidirAjusteEscopo,consultarAjustesDemo,listarAjustesEscopo,consultarAjustesEscopo,consultarAjustesElegiveisEscopo } from "../src/services/ajustesEscopo.js";

import { transferirPneuEscopo,listarTransferenciasEscopo,enviarColetaEscopo,retornarColetaEscopo,importarLoteEscopo,reverterLoteEscopo } from "../src/services/logisticaEscopo.js";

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
  const antesEstorno=await consultarEstornosEscopo(cliente(f1),chaveFin);
  assert.equal(antesEstorno.parcelas.find(p=>p.id===parcela.parcela_id).valor,100);
  assert.ok(antesEstorno.estornos.some(r=>r.estado==="aprovado"));
  await assert.rejects(consultarEstornosEscopo(cliente(op),chaveFin));
  const pagamento=randomUUID();
  await pagarParcelaEscopo(cliente(f1),chaveFin,{id:pagamento,parcela:parcela.parcela_id,data:hojeOperacional()});
  const ativos=ok(await rpc(f1,"listar_pagamentos_ativos_escopo",{p_empresa:"027",p_garagem_id:99601}));
  assert.ok(ativos.some(p=>p.pagamento_id===pagamento));
  // A projeção da fila exclusiva do simulador não deve existir na API real.
  await assert.rejects(consultarEstornosDemo(cliente(f1),chaveFin));
  const estorno=randomUUID();
  await solicitarEstornoEscopo(cliente(f1),chaveFin,{id:estorno,pagamento,motivo:"Ensaio HTTP"});
  const duranteEstorno=await consultarEstornosEscopo(cliente(f2),chaveFin);
  assert.equal(duranteEstorno.estornos.find(r=>r.id===estorno).estado,"pendente");
  assert.ok(duranteEstorno.pagamentos.some(p=>p.pagamento_id===pagamento&&p.estorno_pendente));
  assert.equal(duranteEstorno.parcelas.length,0);
  await assert.rejects(decidirEstornoEscopo(cliente(f1),chaveFin,{id:estorno,aprovar:true,justificativa:"Conferido"}));
  await decidirEstornoEscopo(cliente(f2),chaveFin,{id:estorno,aprovar:true,justificativa:"Conferido"});
  assert.deepEqual(await consultarEscopo(cliente(f1),chaveFin,"financeiro"),{mes:100,aberto:100});
  const depoisEstorno=await consultarEstornosEscopo(cliente(f1),chaveFin,{limite:1});
  assert.equal(depoisEstorno.estornos[0].id,estorno);
  assert.equal(depoisEstorno.estornos[0].estado,"aprovado");
  assert.equal(depoisEstorno.estornos[0].depois.pago_em,null);
  assert.equal(depoisEstorno.parcelas[0].id,parcela.parcela_id);
  assert.deepEqual(depoisEstorno.pagamentos,[]);
  assert.notEqual((await consultarEstornosEscopo(cliente(f1),chaveFin,{limite:1,offsetEstornos:1})).estornos[0].id,estorno);


  // Sucata: identidade da ficha, cancelamento, aprovação independente e baixa.
  const op2=jwt(id(4));
  const filaInicial=await consultarSucatasEscopo(cliente(op),chave);
  assert.deepEqual(filaInicial.motivos,[{codigo:"E6-A",descricao:"Corte E6"}]);
  assert.deepEqual(filaInicial.elegiveis.map(p=>p.fogo),["99504"]);
  assert.ok(filaInicial.fichas.some(f=>f.fogo==="99501"&&f.estado==="baixado"));
  const filaOutroPar=await consultarSucatasEscopo(cliente(op),chaveEscopo({empresa:"027",garagem_id:99502}));
  assert.deepEqual(filaOutroPar.motivos,[{codigo:"E6-B",descricao:"Outro E6"}]);
  assert.deepEqual(filaOutroPar.fichas,[]);
  assert.deepEqual(filaOutroPar.elegiveis.map(p=>p.fogo),["99503"]);
  assert.deepEqual((await consultarSucatasEscopo(cliente(sup),chave)).elegiveis,[]);
  assert.deepEqual(ok(await rpc(sup,"listar_pneus_elegiveis_sucata_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(sem,"listar_sucatas_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(sem,"listar_motivos_sucata_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(sem,"listar_pneus_elegiveis_sucata_escopo",par)),[]);
  negado(await rpc(null,"listar_sucatas_escopo",par));
  await assert.rejects(consultarSucatasEscopo(cliente(adm),chave));
  await assert.rejects(consultarSucatasEscopo(cliente(op),chave,{limite:0}));
  const pedidoSucata={id:randomUUID(),fogo:"99504",acao:"analise",observacao:"Inspeção HTTP"};
  const ficha=await decidirSucataEscopo(cliente(op),chave,pedidoSucata);
  assert.equal(await decidirSucataEscopo(cliente(op),chave,pedidoSucata),ficha);
  await assert.rejects(decidirSucataEscopo(cliente(op2),chave,{...pedidoSucata,id:randomUUID()}));
  const cancelar={id:randomUUID(),fogo:"99504",acao:"cancelar",ficha,observacao:"Revisar inspeção"};
  await assert.rejects(decidirSucataEscopo(cliente(op2),chave,cancelar));
  assert.ok(!(await consultarSucatasEscopo(cliente(op),chave)).elegiveis.some(p=>p.fogo==="99504"));
  await decidirSucataEscopo(cliente(op),chave,cancelar);
  assert.ok((await consultarSucatasEscopo(cliente(op),chave)).elegiveis.some(p=>p.fogo==="99504"));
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
  const filaFinal=await consultarSucatasEscopo(cliente(op),chave);
  assert.equal(filaFinal.fichas.find(f=>f.id===nova).estado,"baixado");
  assert.ok(!Object.hasOwn(filaFinal.fichas.find(f=>f.id===nova),"dados"));
  assert.ok(!Object.hasOwn(filaFinal.fichas.find(f=>f.id===nova),"foto_url"));
  assert.deepEqual(filaFinal.elegiveis,[]);
  const pagina1=await consultarSucatasEscopo(cliente(op),chave,{limite:1});
  const pagina2=await consultarSucatasEscopo(cliente(op),chave,{limite:1,offsetFichas:1,offsetMotivos:1});
  assert.equal(pagina1.fichas.length,1);
  assert.equal(pagina2.fichas.length,1);
  assert.notEqual(pagina1.fichas[0].id,pagina2.fichas[0].id);
  assert.deepEqual(pagina2.motivos,[]);
  await assert.rejects(consultarSucatasDemo(cliente(op),chave));

  // Calibragem: criar evento real pela API e usar o adaptador da aplicação.
  const evento=ok(await rpc(op,"registrar_operacao_pneu_escopo",{...par,p_fogo:"99502",p_tipo:"calibragem",
    p_carro:id(11),p_posicao:"DD",p_dados:{antes:90,depois:100},p_observacao:null}));
  const medInicial=await consultarCorrecoesEscopo(cliente(op),chave);
  assert.deepEqual(medInicial.elegiveis.map(m=>m.evento_id),[evento]);
  assert.deepEqual((await consultarCorrecoesEscopo(cliente(sup),chave)).elegiveis,[]);
  const correcao={id:randomUUID(),evento,tipo:"calibragem",dados:{antes:92,depois:101},motivo:"Conferência HTTP"};
  await solicitarCorrecaoEscopo(cliente(op),chave,correcao);
  assert.equal((await consultarCorrecoesEscopo(cliente(sup),chave)).correcoes.find(r=>r.id===correcao.id).estado,"pendente");
  const medOutro=await consultarCorrecoesEscopo(cliente(op2),chave);
  assert.ok(!medOutro.correcoes.some(r=>r.id===correcao.id));
  assert.deepEqual(medOutro.elegiveis,[]);
  await solicitarCorrecaoEscopo(cliente(op),chave,correcao);
  await assert.rejects(solicitarCorrecaoEscopo(cliente(op2),chave,{...correcao,id:randomUUID()}));
  const decisao={id:correcao.id,aprovar:true,justificativa:"Conferido"};
  await assert.rejects(decidirCorrecaoEscopo(cliente(op),chave,decisao));
  const outraDecisao=await rpc(sup,"decidir_correcao_medicao_escopo",{p_id:correcao.id,p_empresa:"27",p_garagem_id:99501,p_aprovar:true,p_justificativa:"Conferido"});
  negado(outraDecisao);
  await decidirCorrecaoEscopo(cliente(sup),chave,decisao);
  await decidirCorrecaoEscopo(cliente(sup),chave,decisao);
  const medAprovada=await consultarCorrecoesEscopo(cliente(op2),chave);
  assert.equal(medAprovada.correcoes.find(r=>r.id===correcao.id).estado,"aprovado");
  assert.equal(medAprovada.correcoes.find(r=>r.id===correcao.id).motivo,null);
  assert.deepEqual(medAprovada.elegiveis,[]);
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
  const cfNova=(await consultarAjustesEscopo(cliente(ajOp),chaveAj)).conferencias.find(c=>c.id===conferencia);
  assert.equal(cfNova.atualizada,true);
  assert.equal(cfNova.saldo_atual,1);
  assert.deepEqual((await consultarAjustesElegiveisEscopo(cliente(ajOp),chaveAj,conferencia)).map(r=>[r.fogo,r.origem,r.destino]),[["99202","Estoque","E6 Prateleira"]]);
  await assert.rejects(consultarAjustesEscopo(cliente(ajConsulta),chaveAj));
  await assert.rejects(consultarAjustesElegiveisEscopo(cliente(ajSup),chaveAj,conferencia));
  const ajuste={id:randomUUID(),conferencia,fogo:"99202",origem:"Estoque",destino:"E6 Prateleira",motivo:"Conferência HTTP"};
  await solicitarAjusteEscopo(cliente(ajOp),chaveAj,ajuste);
  assert.deepEqual(await consultarAjustesElegiveisEscopo(cliente(ajOutro),chaveAj,conferencia),[]);
  assert.ok(!(await consultarAjustesEscopo(cliente(ajOutro),chaveAj)).ajustes.some(r=>r.id===ajuste.id));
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
  const cfFinal=await consultarAjustesEscopo(cliente(ajSup),chaveAj);
  assert.equal(cfFinal.conferencias.find(c=>c.id===conferencia).atualizada,false);
  assert.equal(cfFinal.ajustes.find(r=>r.id===ajuste.id).depois.localizacao,"E6 PRATELEIRA");
  assert.deepEqual(await consultarAjustesElegiveisEscopo(cliente(ajOp),chaveAj,conferencia),[]);
  await assert.rejects(consultarAjustesDemo(cliente(ajOp),chaveAj));
  console.log("Contratos HTTP operacionais: sucata, calibragem e ajustes conferidos.");


  // Transferência entre garagens, com o mesmo código de empresa.
  const chaveDestino=chaveEscopo({empresa:"027",garagem_id:99502});
  const tr={id:randomUUID(),destino:99501,fogo:"99503",motivo:"Transferência HTTP"};
  await assert.rejects(transferirPneuEscopo(cliente(op2),chaveDestino,tr));
  await transferirPneuEscopo(cliente(op),chaveDestino,tr);
  await transferirPneuEscopo(cliente(op),chaveDestino,tr);
  await assert.rejects(transferirPneuEscopo(cliente(op),chaveDestino,{...tr,id:randomUUID()}));
  assert.ok(!(await consultarEscopo(cliente(op),chaveDestino,"pneus")).some(p=>p.fogo==="99503"));
  assert.ok((await consultarEscopo(cliente(op),chave,"pneus")).some(p=>p.fogo==="99503"));
  const saidas=await listarTransferenciasEscopo(cliente(op),chaveDestino);
  const entradas=await listarTransferenciasEscopo(cliente(op2),chave);
  assert.equal(saidas.filter(t=>t.transferencia_id===tr.id&&t.lado==="saida").length,1);
  assert.equal(entradas.filter(t=>t.transferencia_id===tr.id&&t.lado==="entrada").length,1);
  assert.ok(entradas.every(t=>!Object.hasOwn(t,"origem")&&!Object.hasOwn(t,"destino")));
  await assert.rejects(listarTransferenciasEscopo(cliente(op2),chaveDestino));

  // Reformadora: lote com pneu indisponível deve falhar atomicamente.
  const envio={id:randomUUID(),reformadora:99501,nota:"HTTP-99503",data:hojeOperacional(),linhas:[{fogo:"99503",motivo:"CONSERTO"}]};
  const ruim={...envio,id:randomUUID(),linhas:[...envio.linhas,{fogo:"99504",motivo:"REFORMA"}]};
  await assert.rejects(enviarColetaEscopo(cliente(op),chave,ruim));
  assert.deepEqual(ok(await http("/coletas?select=id&id=eq."+ruim.id,op)),[]);
  assert.equal((await consultarEscopo(cliente(op),chave,"pneus")).find(p=>p.fogo==="99503").posicao,"ESTOQUE");
  await assert.rejects(enviarColetaEscopo(cliente(sup),chave,envio));
  await assert.rejects(enviarColetaEscopo(cliente(op),chave,{...envio,linhas:[{...envio.linhas[0],preco:100}]}));
  await enviarColetaEscopo(cliente(op),chave,envio);
  await enviarColetaEscopo(cliente(op),chave,envio);
  const itens=ok(await http("/itens_coleta?select=id,numero_fogo,status_item&id_coleta=eq."+envio.id,op));
  assert.equal(itens.length,1);
  assert.equal(itens[0].status_item,"NA REFORMADORA");
  assert.equal((await consultarEscopo(cliente(op),chave,"pneus")).find(p=>p.fogo==="99503").situacao,"NA REFORMADORA");
  negado(await http("/itens_coleta?select=valor_reforma&id_coleta=eq."+envio.id,op));
  assert.deepEqual(ok(await http("/coletas?select=id&id=eq."+envio.id,sem)),[]);
  const retorno={id:randomUUID(),coleta:envio.id,data:envio.data,linhas:[{id:itens[0].id,sulco:10}]};
  await assert.rejects(retornarColetaEscopo(cliente(sup),chave,retorno));
  await retornarColetaEscopo(cliente(op),chave,retorno);
  await retornarColetaEscopo(cliente(op),chave,retorno);
  await assert.rejects(retornarColetaEscopo(cliente(op),chave,{...retorno,id:randomUUID()}));
  assert.equal(ok(await http("/coletas?select=status&id=eq."+envio.id,op))[0].status,"FINALIZADA");
  const devolvido=(await consultarEscopo(cliente(op),chave,"pneus")).find(p=>p.fogo==="99503");
  assert.equal(devolvido.posicao,"ESTOQUE");
  assert.equal(devolvido.sulco,10);
  assert.equal(devolvido.vida,"NOVO");
  // Devolver à garagem de origem preserva o controle positivo de revogação.
  const volta={id:randomUUID(),destino:99502,fogo:"99503",motivo:"Retorno ao estoque HTTP"};
  await assert.rejects(transferirPneuEscopo(cliente(op2),chave,volta));
  await transferirPneuEscopo(cliente(op),chave,volta);
  assert.ok((await consultarEscopo(cliente(op),chaveDestino,"pneus")).some(p=>p.fogo==="99503"));

  // Importação: preservar zeros à esquerda e testar rollback de lote misto.
  const linhaNova={empresa:"027",fogo:"099501",dot:"0010",vida:"NOVO",medida:"275/80R22,5"};
  const lote={id:randomUUID(),tipo:"pneus",arquivo:"ensaio-http.csv",linhas:[linhaNova]};
  const misto={...lote,id:randomUUID(),linhas:[linhaNova,{...linhaNova,empresa:"27",fogo:"099502"}]};
  await assert.rejects(importarLoteEscopo(cliente(op),chave,misto));
  negado(await rpc(op,"importar_lote_frota_escopo",{...par,p_id:misto.id,p_tipo:misto.tipo,p_arquivo:misto.arquivo,p_linhas:misto.linhas}));
  assert.ok(!(await consultarEscopo(cliente(op),chave,"pneus")).some(p=>p.fogo===linhaNova.fogo));
  await importarLoteEscopo(cliente(op),chave,lote);
  await importarLoteEscopo(cliente(op),chave,lote);
  await assert.rejects(importarLoteEscopo(cliente(op),chave,{...lote,id:randomUUID()}));
  assert.ok((await consultarEscopo(cliente(op),chave,"pneus")).some(p=>p.fogo==="099501"&&p.uid==="027-099501"));
  const historicoLote=ok(await http("/frota_importacoes?select=id,tipo,arquivo,quantidade&id=eq."+lote.id,op));
  assert.deepEqual(historicoLote,[{id:lote.id,tipo:"pneus",arquivo:lote.arquivo,quantidade:1}]);
  negado(await http("/frota_importacoes?select=assinatura&id=eq."+lote.id,op));
  assert.deepEqual(ok(await http("/frota_importacoes?select=id&id=eq."+lote.id,sem)),[]);
  const reversao={id:lote.id,motivo:"Cadastro fictício incorreto"};
  await assert.rejects(reverterLoteEscopo(cliente(op),chave,reversao));
  await reverterLoteEscopo(cliente(sup),chave,reversao);
  await reverterLoteEscopo(cliente(sup),chave,reversao);
  assert.ok(!(await consultarEscopo(cliente(op),chave,"pneus")).some(p=>p.fogo==="099501"));
  assert.equal(ok(await http("/frota_importacoes?select=id&id=eq."+lote.id,op)).length,1);
  await assert.rejects(importarLoteEscopo(cliente(op),chave,lote));
  await assert.rejects(importarLoteEscopo(cliente(op),chave,{...lote,id:randomUUID()}));
  const trilhaImportacao=ok(await rpc(adm,"consultar_auditoria_frota_escopo",{...par,p_modulo:"importacao"}));
  assert.equal(trilhaImportacao.filter(r=>r.chave.includes(lote.id)).length,2);
  console.log("Contratos HTTP: transferências, reformadora e importações conferidos.");

  const montagens=ok(await rpc(op,"listar_montagens_escopo",par));
  assert.ok(montagens.some(m=>m.fogo==="99502"&&m.posicao==="DD"));
  assert.deepEqual(ok(await rpc(sem,"listar_montagens_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(sem,"listar_locais_retirada_escopo",par)),[]);
  negado(await rpc(null,"listar_montagens_escopo",par));
  const bloqueado=await rpc(op,"registrar_operacao_pneu_escopo",{...par,p_fogo:"99504",p_tipo:"instalacao",p_carro:id(11),p_posicao:"DE",p_dados:{},p_observacao:null});
  assert.equal(bloqueado.status,400);
  assert.equal(bloqueado.error.code,"22023");
  // Revogação pela RPC administrativa, não por alteração manual do banco.
  const alvo=vinculos.find(v=>v.empresa==="027"&&v.garagem_id===99501);
  await alterarVinculoEscopo(cliente(adm),chave,{id:randomUUID(),usuario:id(1),perfil:"operador",ativo:false,revisao:alvo.revisao,motivo:"Revogação HTTP"});
  const depois=await obterVinculos(cliente(op)); // exatamente o mesmo JWT
  assert.ok(!depois.some(v=>v.empresa==="027"&&v.garagem_id===99501));
  assert.ok(depois.some(v=>v.empresa==="027"&&v.garagem_id===99502));
  assert.deepEqual(ok(await rpc(op,"relatorio_pneus_escopo",par)),[]);
  await assert.rejects(consultarEscopo(cliente(op),chave,"pneus"));
  await assert.rejects(consultarSucatasEscopo(cliente(op),chave));
  await assert.rejects(consultarCorrecoesEscopo(cliente(op),chave));
  for(const nome of ["listar_correcoes_medicao_escopo","listar_medicoes_elegiveis_escopo","listar_estornos_escopo","listar_parcelas_abertas_escopo","listar_ajustes_resumidos_escopo","listar_conferencias_ajuste_escopo"]){
    assert.deepEqual(ok(await rpc(sem,nome,par)),[]);
    negado(await rpc(null,nome,par));
  }
  assert.deepEqual(ok(await rpc(sem,"listar_ajustes_elegiveis_escopo",{...parAj,p_conferencia:conferencia})),[]);
  assert.deepEqual(ok(await rpc(op,"listar_correcoes_medicao_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(op,"listar_medicoes_elegiveis_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(op,"listar_sucatas_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(op,"listar_motivos_sucata_escopo",par)),[]);
  assert.deepEqual(ok(await rpc(op,"listar_pneus_elegiveis_sucata_escopo",par)),[]);
  assert.ok((await consultarEscopo(cliente(op),chaveEscopo({empresa:"027",garagem_id:99502}),"pneus")).length>0);
});
