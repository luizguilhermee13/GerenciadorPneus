import assert from "node:assert/strict";
import test from "node:test";
import process from "node:process";
import { createRequire } from "node:module";
import { join } from "node:path";

// Ferramenta instalada separadamente no CI, sem alterar as dependências do app.
const prefix=process.env.FROTA_BROWSER_PREFIX;
if(!prefix) throw Error("Defina FROTA_BROWSER_PREFIX com a instalação de playwright.");
const require=createRequire(join(prefix,"package.json"));
const {chromium}=require("playwright");
const base=process.env.FROTA_PREVIEW_URL??"http://127.0.0.1:4173";
const origin=new URL(base).origin;
const par=JSON.stringify(["027",1]);
const outro=JSON.stringify(["27",1]);
const status="Ação registrada na demonstração.";

async function abrir(t,viewport){
  const browser=await chromium.launch({headless:true});
  t.after(()=>browser.close());
  const context=await browser.newContext({viewport,locale:"pt-BR",timezoneId:"America/Sao_Paulo"});
  const erros=[], externos=[];
  const page=await context.newPage();
  page.setDefaultTimeout(10000);
  page.on("pageerror",e=>erros.push(e.message));
  // Bloqueia todo HTTP externo; requisições de dados não devem nem ser tentadas.
  await context.route("**/*",route=>{
    const req=route.request();
    if(new URL(req.url()).origin===origin)return route.continue();
    if(["fetch","xhr","websocket"].includes(req.resourceType()))externos.push(req.url());
    return route.abort();
  });
  t.after(()=>{assert.deepEqual(erros,[],"Erros JS no navegador");assert.deepEqual(externos,[],"Consulta externa no preview");});
  await page.goto(base+"/etapa-6");
  await page.getByRole("button",{name:"Entrar como operador",exact:true}).click();
  await page.getByRole("heading",{name:"Gestão de acessos e escopos"}).waitFor();
  return page;
}
const botao=(p,n)=>p.getByRole("button",{name:n,exact:true});
const linha=(p,t)=>p.getByRole("row").filter({hasText:t});
async function identidade(p,n,escopo=par){
  await p.getByLabel("Identidade de teste").selectOption(n);
  await p.getByLabel("Empresa e garagem").selectOption(escopo);
}
async function aba(p,n){await botao(p,n).click();}
async function confirmar(p,label,txt){
  await p.locator("form").getByLabel(label).fill(txt);
  await botao(p,"Confirmar").click();
  await p.getByRole("status").filter({hasText:status}).waitFor();
}
async function ausente(locator){assert.equal(await locator.count(),0);}
async function celula(p,row,text){await linha(p,row).getByRole("cell",{name:text,exact:true}).waitFor();}

test("preview desktop: decisões, isolamento, revogação e descarte de estado",{timeout:120000},async t=>{
  const p=await abrir(t,{width:1440,height:900});
  await identidade(p,"operador");
  await aba(p,"Aprovações de sucateamento");
  await p.getByLabel("Pneu disponível para análise").selectOption("00001");
  await botao(p,"Solicitar análise").click();
  assert.equal(await botao(p,"Confirmar").isEnabled(),false);
  await confirmar(p,"Justificativa","Inspeção E2E");
  await celula(p,"Inspeção E2E","Em análise");
  await ausente(botao(p,"Aprovar"));

  await identidade(p,"supervisor");
  await aba(p,"Aprovações de sucateamento");
  await linha(p,"Inspeção E2E").getByRole("button",{name:"Aprovar",exact:true}).click();
  await p.getByLabel("Motivo de sucateamento").selectOption("DEMO-CORTE");
  await confirmar(p,"Justificativa","Aprovado E2E");
  await celula(p,"Inspeção E2E","Aguardando baixa");
  await p.getByLabel("Empresa e garagem").selectOption(outro);
  await aba(p,"Aprovações de sucateamento");
  await p.getByText("Nenhuma ficha neste filtro.",{exact:true}).waitFor();
  await ausente(linha(p,"Inspeção E2E"));

  await identidade(p,"operador");
  await aba(p,"Aprovações de sucateamento");
  await botao(p,"Confirmar baixa").click();
  await confirmar(p,"Justificativa","Baixa E2E");
  await celula(p,"Inspeção E2E","Baixado");
  await aba(p,"Pneus no escopo");
  await celula(p,"00001","SUCATA");

  await aba(p,"Correções de medições");
  await p.getByLabel("Medição elegível").selectOption("20000000-0000-4000-8000-000000000001");
  await botao(p,"Solicitar correção").click();
  await p.getByLabel("Sulco corrigido (mm)").fill("7");
  await confirmar(p,"Motivo","Sulco E2E");
  await identidade(p,"supervisor");
  await aba(p,"Correções de medições");
  await linha(p,"Sulco E2E").getByRole("button",{name:"Aprovar",exact:true}).click();
  await confirmar(p,"Justificativa da decisão","Conferido E2E");
  await celula(p,"Sulco E2E","Aprovado");
  await aba(p,"Pneus no escopo");
  await celula(p,"00003","7");

  await identidade(p,"operador");
  await aba(p,"Ajustes de estoque");
  const selecao=p.getByLabel("Ajuste elegível");
  await selecao.locator("option").filter({hasText:"Fogo 00005"}).waitFor({state:"attached"});
  await selecao.selectOption({label:"Fogo 00005 · Prateleira A → Estoque"});
  await botao(p,"Solicitar ajuste").click();
  await confirmar(p,"Motivo da solicitação","Ajuste E2E");
  await identidade(p,"supervisor");
  await aba(p,"Ajustes de estoque");
  await linha(p,"Ajuste E2E").getByRole("button",{name:"Aprovar",exact:true}).click();
  await confirmar(p,"Justificativa da decisão","Conferido E2E");
  await celula(p,"Ajuste E2E","Aprovado");
  await p.getByRole("cell",{name:"Desatualizada",exact:true}).waitFor();

  await identidade(p,"financeiro");
  await aba(p,"Estornos financeiros");
  await botao(p,"Solicitar estorno").click();
  await confirmar(p,"Motivo do estorno","Estorno E2E");
  await p.getByText("Requer outro financeiro",{exact:true}).waitFor();
  await ausente(botao(p,"Aprovar"));
  await identidade(p,"financeiro2");
  await aba(p,"Estornos financeiros");
  await linha(p,"Estorno E2E").getByRole("button",{name:"Aprovar",exact:true}).click();
  await confirmar(p,"Justificativa da decisão","Conferido E2E");
  await celula(p,"Estorno E2E","Aprovado");
  await p.getByText("Nenhum pagamento ativo.",{exact:true}).waitFor();
  await aba(p,"Resumo financeiro");
  await p.locator(".fleet-kpi").filter({hasText:"Parcelas em aberto"}).getByText(/3\.500,00/).waitFor();

  await identidade(p,"administrador");
  await aba(p,"Auditoria");
  await p.getByRole("cell",{name:"estorno_aprovado",exact:true}).waitFor();
  await ausente(botao(p,"Estornos financeiros"));
  await aba(p,"Usuários e vínculos");
  await linha(p,"Operador demo").getByRole("button",{name:"Editar vínculo",exact:true}).click();
  await p.locator("form").getByLabel("Vínculo").selectOption("false");
  await p.locator("form").getByLabel("Motivo da alteração").fill("Revogação E2E");
  await botao(p,"Confirmar alteração").click();
  await celula(p,"Operador demo","Inativo");
  await p.getByLabel("Identidade de teste").selectOption("operador");
  await p.getByLabel("Empresa e garagem").locator("option").filter({hasText:"Empresa 027 · Garagem 2"}).waitFor({state:"attached"});
  await ausente(p.getByLabel("Empresa e garagem").locator("option").filter({hasText:"Empresa 027 · Garagem 1"}));

  // Sair e entrar recria ambiente; nenhum estado sobreviverá à recarga.
  await p.reload();
  await botao(p,"Entrar como consulta").click();
  await p.getByRole("heading",{name:"Gestão de acessos e escopos"}).waitFor();
  await identidade(p,"consulta");
  await celula(p,"00001","DISPONÍVEL");
  await ausente(botao(p,"Ajustes de estoque"));
  await ausente(botao(p,"Estornos financeiros"));
});
test("preview mobile: menu, navegação, tabelas contidas e formulário",{timeout:60000},async t=>{
  const p=await abrir(t,{width:360,height:800});
  await botao(p,"Abrir menu").click();
  await p.getByRole("navigation",{name:"Menu principal"}).getByRole("link",{name:"Acessos · Etapa 6"}).click();
  await identidade(p,"operador");
  await aba(p,"Ajustes de estoque");
  await p.getByRole("heading",{name:"Conferências de referência"}).waitFor();
  assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),"Página extrapola largura mobile");
  const scroller=p.locator(".fleet-etapa6 .fleet-scroll").first();
  assert.ok(await scroller.evaluate(e=>e.scrollWidth>e.clientWidth),"Tabela larga não está em rolagem interna");
  await aba(p,"Aprovações de sucateamento");
  await p.getByLabel("Pneu disponível para análise").selectOption("00001");
  await botao(p,"Solicitar análise").click();
  await p.locator("form").getByLabel("Justificativa").fill("Teste mobile");
  assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),"Formulário extrapola largura mobile");
  await botao(p,"Confirmar").click();
  await celula(p,"Teste mobile","Em análise");
});
