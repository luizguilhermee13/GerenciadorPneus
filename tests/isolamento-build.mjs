import assert from "node:assert/strict";
import { readFile, readdir } from "node:fs/promises";
import { join, resolve } from "node:path";
import process from "node:process";

const [modo,pasta="dist"]=process.argv.slice(2);
assert.ok(["real","preview","homologacao"].includes(modo),"Informe real, preview ou homologacao.");
const raiz=resolve(pasta);
const manifesto=JSON.parse(await readFile(join(raiz,".vite/manifest.json"),"utf8"));
async function arquivos(dir){
  const itens=await readdir(dir,{withFileTypes:true});
  return (await Promise.all(itens.map(i=>i.isDirectory()?arquivos(join(dir,i.name)):[join(dir,i.name)]))).flat();
}
const js=(await arquivos(raiz)).filter(p=>/\.(?:js|mjs)$/.test(p));
assert.ok(js.length>0,"Build sem JavaScript.");
const bundles=await Promise.all(js.map(p=>readFile(p,"utf8")));
const tem=texto=>bundles.some(b=>b.includes(texto));
const marcadores=[
  "Gestão de acessos e escopos",
  "demo_listar_sucatas",
  "demo_listar_correcoes_medicao",
  "demo_contexto_ajustes",
  "demo_contexto_estornos",
  "entrarPreview",
];
const etapa=Object.entries(manifesto).filter(([chave,v])=>[chave,v.src??""].some(s=>s.includes("pages/Etapa6/")));
if(modo==="real"){
  assert.equal(etapa.length,0,"Módulo demonstrativo da etapa 6 presente no manifesto real.");
  for(const m of marcadores)assert.equal(tem(m),false,"Simulador presente no bundle real: "+m);
  assert.equal(tem("Configure VITE_SUPABASE_URL e VITE_SUPABASE_ANON_KEY para iniciar."),true,"Cliente real não identificado.");
}else if(modo==="preview"){
  assert.ok(etapa.length>0,"Módulo da etapa 6 ausente no preview.");
  for(const m of marcadores)assert.equal(tem(m),true,"Marcador demonstrativo ausente: "+m);
  assert.equal(tem("Configure VITE_SUPABASE_URL e VITE_SUPABASE_ANON_KEY para iniciar."),false,"Cliente real presente no preview.");
}
// Canários inofensivos, fornecidos apenas pela CI: nenhum build de preview
// pode incorporar endereço ou chave do cliente real, mesmo com variáveis definidas.
if(modo==="preview"){
  for(const m of ["frota-isolamento.invalid","sb_publishable_frota_ci_canario_sem_acesso"])
    assert.equal(tem(m),false,"Variável de cliente real incorporada no preview: "+m);
}
console.log("Isolamento do build "+modo+" conferido em "+js.length+" arquivos JS.");

// O candidato tem entrada própria; produção e preview não a incorporam.
assert.equal(tem("Ambiente integrado de homologação"),modo==="homologacao","Separação da interface integrada inválida.");
assert.equal(tem("Homologação isolada · Gerenciador de Pneus"),modo==="homologacao","Entrada de homologação fora do build dedicado.");
if(modo==="homologacao"){
 assert.ok(Object.values(manifesto).some(v=>v.src==="homologacao.html"&&v.isEntry),"Entrada HTML dedicada ausente.");
 assert.equal(tem("Entrar no Gerenciador de Pneus"),false,"Login legado no candidato.");
 for(const m of marcadores)assert.equal(tem(m),false,"Simulador no candidato: "+m);
 assert.equal(tem("https://hhhhhhhhhhhhhhhhhhhh.supabase.co"),true,"URL canário ausente.");
 assert.equal(tem("sb_publishable_canario_sem_acesso"),true,"Chave canário ausente.");
 assert.equal(tem("frota-isolamento.invalid"),false,"Configuração legada no candidato.");
 assert.equal(tem("sb_publishable_frota_ci_canario_sem_acesso"),false,"Chave legada no candidato.");
}
