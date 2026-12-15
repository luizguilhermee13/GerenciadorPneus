import assert from "node:assert/strict";
import test from "node:test";
import {readFile,readdir} from "node:fs/promises";
const ler=rel=>readFile(new URL("../"+rel,import.meta.url),"utf8");
test("manifesto das propostas confere inventário e ordem dos dois ensaios",async()=>{
 const m=JSON.parse(await ler("supabase/propostas/manifesto-etapa-6.json"));
 assert.equal(m.status,"candidato_apenas_ci");
 assert.equal(m.aplicacaoRemotaAutorizada,false);
 assert.ok(m.ordem.length>0);
 assert.equal(new Set(m.ordem).size,m.ordem.length);
 assert.ok(m.ordem.every(n=>/^etapa-6-[a-z-]+\.sql$/.test(n)));
 const arquivos=(await readdir(new URL("../supabase/propostas/",import.meta.url))).filter(n=>/^etapa-6-.*\.sql$/.test(n));
 assert.deepEqual([...m.ordem].sort(),arquivos.sort());
 for(const arq of ["tests/concorrencia-escopos-fixture.sql","tests/seguranca-integrada-escopos.sql"]){
  const fonte=await ler(arq);
  const ordem=[...fonte.matchAll(/^\\ir \.\.\/supabase\/propostas\/(etapa-6-[^\s]+\.sql)$/gm)].map(x=>x[1]);
  assert.deepEqual(ordem,m.ordem,arq);
 }
});
