import assert from "node:assert/strict";
import test from "node:test";
import { perfilLegado, avaliarPermissaoProposta, permissoesPropostas } from "../src/services/permissoes.js";

const sessao = app_metadata => ({ user: { app_metadata } });
const base = { usuario: "u1", perfil: "operador", empresa: "027", garagem: "G01",
  vinculos: [{ empresa: "027", garagem: "G01", confirmado: true },
    { empresa: "27", garagem: "G02", confirmado: true }],
  acao: "operacao.registrar" };
const pode = overrides => avaliarPermissaoProposta({ ...base, ...overrides });

test("perfis atuais continuam alinhados com as políticas legadas", () => {
  assert.equal(perfilLegado(sessao({ frota_perfil: "consulta" })), "consulta");
  assert.equal(perfilLegado(sessao({ frota_perfil: "operador" })), "operador");
  assert.equal(perfilLegado(sessao({ frota_operador: true })), "operador");
  assert.equal(perfilLegado(sessao({ frota_perfil: "consulta", frota_operador: true })), "operador");
  assert.equal(perfilLegado(sessao({ frota_operador: "true" })), null);
  assert.equal(perfilLegado({ user: { user_metadata: { frota_perfil: "operador" } } }), null);
  assert.equal(perfilLegado(null), null);
  for (const perfil of ["administrador", "supervisor", "financeiro"]) {
    assert.equal(perfilLegado(sessao({ frota_perfil: perfil })), null);
  }
});

test("escopo proposto exige o par empresa/garagem confirmado e conserva zeros", () => {
  assert.equal(pode(), true);
  assert.equal(pode({ empresa: "27" }), false);
  assert.equal(pode({ empresa: "27", garagem: "G02" }), true);
  assert.equal(pode({ empresa: 27 }), false);
  assert.equal(pode({ empresa: "*" }), false);
  assert.equal(pode({ garagem: "" }), false);
  assert.equal(pode({ vinculos: [{ empresa: "027", garagem: "G01", confirmado: false }] }), false);
  assert.equal(pode({ vinculos: null }), false);
  assert.equal(pode({ usuario: "" }), false);
});

test("princípio do menor privilégio na matriz proposta", () => {
  assert.equal(pode({ perfil: "consulta" }), false);
  assert.equal(pode({ perfil: "consulta", acao: "operacao.exportar" }), true);
  assert.equal(pode({ perfil: "consulta", acao: "financeiro.ler" }), false);
  assert.equal(pode({ perfil: "financeiro", acao: "financeiro.registrar" }), true);
  assert.equal(pode({ perfil: "financeiro" }), false);
  assert.equal(pode({ perfil: "administrador" }), false);
  assert.equal(pode({ perfil: "administrador", acao: "auditoria.ler" }), true);
  assert.equal(pode({ perfil: "desconhecido" }), false);
  assert.equal(pode({ perfil: "toString" }), false);
  assert.equal(pode({ acao: "acao.inexistente" }), false);
  assert.equal(Object.keys(permissoesPropostas).length, 5);
});

test("aprovação não permite autoaprovação nem solicitante desconhecido", () => {
  assert.equal(pode({ acao: "sucata.solicitar" }), true);
  assert.equal(pode({ acao: "sucata.aprovar", solicitante: "u2" }), false);
  const proposta = { perfil: "supervisor", acao: "sucata.aprovar" };
  assert.equal(pode(proposta), false);
  assert.equal(pode({ ...proposta, solicitante: "u1" }), false);
  assert.equal(pode({ ...proposta, solicitante: "u2" }), true);
  assert.equal(pode({ ...proposta, solicitante: "u2", empresa: "27" }), false);
});

test("administração proposta exige alvo e proíbe alteração do próprio acesso", () => {
  const proposta = { perfil: "administrador", acao: "acessos.alterar" };
  assert.equal(pode(proposta), false);
  assert.equal(pode({ ...proposta, alvo: "u1" }), false);
  assert.equal(pode({ ...proposta, alvo: "u2" }), true);
  assert.equal(pode({ ...proposta, alvo: "u2", garagem: "G02" }), false);
  assert.equal(pode({ ...proposta, perfil: "operador", alvo: "u2" }), false);
});
