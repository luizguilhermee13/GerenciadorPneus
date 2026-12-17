import test from "node:test";
import assert from "node:assert/strict";
import { montarMovimento, posicoes } from "../src/services/movimentoConfirmado.js";
import { montarRegistroFrota, salvarRegistroFrota } from "../src/services/registrosFrota.js";
import { montarConferencia } from "../src/services/conferenciaEscopo.js";

test("identidade textual permanece consistente entre movimento, calibragem e inventário", () => {
  for (const empresa of ["27", "027"]) {
    const pneu = { Emp: empresa, "Nr Pneu": "0001" };
    const movimento = montarMovimento(pneu, { tipo: "instalacao", carro: "0002", posicao: "DD", observacao: "Conferido", confirmado: true });
    const calibragem = montarRegistroFrota("calibragem", { empresa, numero_fogo: "0001", pressao: "100" });
    const inventario = montarConferencia({ empresa, garagem: null, medida: "275", sistema: "1" }, "1", "");
    assert.equal(movimento.p_empresa, calibragem.empresa);
    assert.equal(movimento.p_fogo, calibragem.numero_fogo);
    assert.equal(inventario.empresa, empresa);
    assert.equal(movimento.p_carro, "0002");
  }
});

test("contratos de montagem, medição e retirada mantêm posição e identidade", () => {
  const pneu = { Emp: "027", "Nr Pneu": "0001" };
  for (const posicao of posicoes) {
    const base = { carro: "0002", posicao, observacao: "Conferido", confirmado: true };
    const instalar = montarMovimento(pneu, { ...base, tipo: "instalacao" });
    const medir = montarMovimento(pneu, { ...base, tipo: "sulco", mm: "7.125" });
    const retirar = montarMovimento(pneu, { ...base, tipo: "retirada", garagem: "2" });
    for (const registro of [instalar, medir, retirar]) {
      assert.equal(registro.p_posicao, posicao);
      assert.equal(registro.p_fogo, "0001");
      assert.equal(registro.p_empresa, "027");
    }
    assert.equal(instalar.p_garagem, null);
    assert.equal(medir.p_mm, 7.125);
    assert.equal(retirar.p_garagem, 2);
    assert.equal(retirar.p_mm, null);
  }
});

test("reenvio de quilometragem não aceita registro de outro veículo ou leitura", async () => {
  const registro = montarRegistroFrota("controle-km", { carro: "0002", odometro: "100" });
  for (const anterior of [{ ...registro, carro: "2" }, { ...registro, odometro: 101 }]) {
    const cliente = { from: () => ({
      insert: () => ({ select: () => ({ single: async () => ({ error: { code: "23505" } }) }) }),
      select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: { id: "pedido", ...anterior } }) }) }),
    }) };
    await assert.rejects(salvarRegistroFrota(cliente, "pedido", registro));
  }
});
