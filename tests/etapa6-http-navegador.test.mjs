import assert from "node:assert/strict";
import test from "node:test";
import process from "node:process";
import {createRequire} from "node:module";
import {join} from "node:path";
import {createHmac} from "node:crypto";
import {Buffer} from "node:buffer";
const {chromium}=createRequire(join(process.env.FROTA_BROWSER_PREFIX,"package.json"))("playwright");
const api=process.env.FROTA_HTTP_TEST_URL,secret=process.env.FROTA_HTTP_JWT_SECRET;
assert.equal(api,"http://127.0.0.1:33001");
assert.ok(/^[a-f0-9]{64}$/.test(secret));
const base="http://127.0.0.1:4174";
const id=(grupo,n)=>"a69"+grupo+"0000-0000-4000-8000-"+String(n).padStart(12,"0");
function token(sub){
  const b64=v=>Buffer.from(JSON.stringify(v)).toString("base64url");
  const h=b64({alg:"HS256",typ:"JWT"})+"."+b64({role:"authenticated",sub,exp:Math.floor(Date.now()/1000)+600});
  return h+"."+createHmac("sha256",secret).update(h).digest("base64url");
}
test("Interfaces em navegador com API descartável, paginação, retry e gravação",{timeout:120000},async t=>{
  const browser=await chromium.launch();
  t.after(()=>browser.close());
  const erros=[],chamadas=[];
  async function abrir(modulo,usuario,garagem,{falhar=false,mobile=false}={}){
    const ctx=await browser.newContext({viewport:mobile?{width:360,height:800}:{width:1280,height:900}});
    const page=await ctx.newPage();
    page.on("pageerror",e=>erros.push(e.message));
    let falha=!!falhar;
    await ctx.route("**/*",async route=>{
      const url=new URL(route.request().url());
      if(url.origin!==base)return route.abort();
      if(!url.pathname.startsWith("/__frota_ci_rpc/"))return route.continue();
      const nome=url.pathname.split("/").at(-1);
      assert.match(nome,/^[a-z_]+$/);
      chamadas.push(nome);
      if(falha&&nome==="listar_sucatas_escopo"){falha=false;return route.fulfill({status:503,contentType:"application/json",body:'{"code":"TESTE"}'});}
      const res=await fetch(api+"/rpc/"+nome,{method:"POST",headers:{Authorization:"Bearer "+token(usuario),"Content-Type":"application/json"},body:route.request().postData(),signal:AbortSignal.timeout(10000)});
      await route.fulfill({status:res.status,contentType:"application/json",body:await res.text()});
    });
    await page.goto(base+"/tests/etapa6-http.html?"+new URLSearchParams({modulo,usuario,garagem}));
    return page;
  }
  const op=id(5,1),op2=id(5,4),sup=id(5,2),fin=id(6,1);
  const suc=await abrir("sucatas",op2,99501,{falhar:true,mobile:true});
  await suc.getByRole("alert").filter({hasText:"Fila indisponível"}).waitFor();
  await suc.getByRole("button",{name:"Tentar novamente"}).click();
  await suc.getByRole("heading",{name:"Sucateamento · Aprovações"}).waitFor();
  const pag=suc.getByRole("group",{name:"Fichas",exact:true});
  await pag.getByText("Fichas · Página 1 · 1 registro(s)").waitFor();
  await pag.getByRole("button",{name:"Próxima"}).click();
  await pag.getByText("Fichas · Página 2 · 1 registro(s)").waitFor();
  await pag.getByRole("button",{name:"Anterior"}).click();
  await pag.getByText("Fichas · Página 1 · 1 registro(s)").waitFor();
  assert.ok(await suc.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),"Overflow global mobile");
  // O primeiro operador já teve o par 99501 revogado no ensaio HTTP anterior.
  const neg=await abrir("sucatas",op,99501);
  await neg.getByRole("alert").waitFor();
  const outro=await abrir("sucatas",op,99502);
  await outro.getByLabel("Pneu disponível para análise").selectOption("99503");
  await outro.getByRole("button",{name:"Solicitar análise",exact:true}).click();
  await outro.getByLabel("Justificativa").fill("Ensaio navegador HTTP");
  await outro.getByRole("button",{name:"Confirmar",exact:true}).click();
  await outro.getByRole("status").filter({hasText:"Ação registrada no ambiente de teste."}).waitFor();
  await outro.getByRole("row").filter({hasText:"Ensaio navegador HTTP"}).getByRole("cell",{name:"Em análise",exact:true}).waitFor();
  await outro.getByRole("button",{name:"Cancelar ficha",exact:true}).click();
  await outro.getByLabel("Justificativa").fill("Encerramento do ensaio");
  await outro.getByRole("button",{name:"Confirmar",exact:true}).click();
  await outro.getByRole("row").filter({hasText:"Ensaio navegador HTTP"}).getByRole("cell",{name:"Cancelado",exact:true}).waitFor();
  const cor=await abrir("correcoes",sup,99501);
  await cor.getByRole("heading",{name:"Histórico de medições"}).waitFor();
  await cor.getByRole("group",{name:"Correções",exact:true}).getByText("Correções · Página 1 · 1 registro(s)").waitFor();
  const aj=await abrir("ajustes",id(2,1),99201);
  await aj.getByRole("heading",{name:"Conferências de referência"}).waitFor();
  await aj.getByText("Desatualizada",{exact:true}).first().waitFor();
  await aj.getByLabel("Conferência para ajuste").waitFor();
  const est=await abrir("estornos",fin,99601);
  await est.getByRole("heading",{name:"Parcelas em aberto"}).waitFor();
  await est.getByRole("button",{name:"Registrar quitação",exact:true}).waitFor();
  assert.ok(chamadas.includes("registrar_sucata_pneu_decisao_escopo"));
  for(const nome of ["listar_sucatas_escopo","listar_correcoes_medicao_escopo","listar_conferencias_ajuste_escopo","listar_estornos_escopo"])assert.ok(chamadas.includes(nome),nome);
  assert.ok(!chamadas.some(n=>n.startsWith("demo_")));
  assert.deepEqual(erros,[]);
});
