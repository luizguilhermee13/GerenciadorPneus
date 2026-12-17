import assert from "node:assert/strict";
import test from "node:test";
import { validarConfigSupabase } from "../src/services/configSupabase.mjs";
import { perfilFrota } from "../src/services/perfilFrota.mjs";

const url = "https://projetoteste.supabase.co";
const jwt = (role, ref = "projetoteste") => ["e30", Buffer.from(JSON.stringify({ role, ref })).toString("base64url"), "fake"].join(".");
const config = (chave, destino = url) => ({ VITE_SUPABASE_URL: destino, VITE_SUPABASE_ANON_KEY: chave });
test("aceita somente configuração pública compatível", () => {
  for (const chave of [jwt("anon"), "sb_publishable_teste"]) assert.deepEqual(validarConfigSupabase(config(chave)), { url, chave });
});
test("rejeita chaves privilegiadas, inesperadas e projeto JWT divergente, sem exibir a chave", () => {
  for (const chave of [jwt("service_role"), jwt("authenticated"), jwt("anon", "outro"), "sb_secret_teste", "invalida", "", "e30.abc.fake"]) {
    assert.throws(() => validarConfigSupabase(config(chave)), /Configuração Supabase inválida/);
  }
});
test("rejeita URL insegura ou parâmetros e permite servidor local de teste", () => {
  for (const destino of ["http://projetoteste.supabase.co", url + "/rest/v1", url + "?x=1", "https://user:pass@projetoteste.supabase.co", ""]) {
    assert.throws(() => validarConfigSupabase(config("sb_publishable_teste", destino)), /Configuração Supabase inválida/);
  }
  assert.equal(validarConfigSupabase(config(jwt("anon"), "http://127.0.0.1:54321")).url, "http://127.0.0.1:54321");
});
const sessao = (app_metadata, extras = {}) => ({ user: { id: "teste", app_metadata, ...extras } });
test("preserva perfis e precedência do marcador legado", () => {
  assert.equal(perfilFrota(sessao({ frota_perfil: "consulta" })), "consulta");
  assert.equal(perfilFrota(sessao({ frota_perfil: "operador" })), "operador");
  assert.equal(perfilFrota(sessao({ frota_perfil: "consulta", frota_operador: true })), "operador");
});
test("nega contas anônimas, perfis ausentes ou metadados editáveis", () => {
  for (const s of [null, {}, sessao({ frota_operador: true }, { is_anonymous: true }), sessao({}, { user_metadata: { frota_operador: true } }), sessao({ frota_operador: "true" }), sessao({ frota_perfil: "administrador" }), sessao({ frota_operador: true }, { id: null })]) assert.equal(perfilFrota(s), null);
});
