// Contrato do registro de frota existente. Identificadores são textos.
const texto = valor => String(valor ?? "").trim();
export function montarRegistroFrota(tipo, campos) {
  const observacao = texto(campos.observacao);
  if (observacao.length > 500) throw new Error("Observação limitada a 500 caracteres.");
  const base = { tipo, observacao: observacao || null };
  if (tipo === "calibragem") {
    const empresa = texto(campos.empresa), numero_fogo = texto(campos.numero_fogo);
    const pressao = Number(texto(campos.pressao));
    if (!empresa || !numero_fogo || !Number.isFinite(pressao) || pressao <= 0)
      throw new Error("Informe empresa, fogo e pressão positiva.");
    return { ...base, empresa, numero_fogo, pressao };
  }
  if (tipo === "controle-km") {
    const carro = texto(campos.carro), valor = texto(campos.odometro);
    const odometro = Number(valor);
    if (!carro || !/^\d+$/.test(valor) || !Number.isSafeInteger(odometro) || odometro < 0)
      throw new Error("Informe o veículo e um odômetro inteiro não negativo.");
    return { ...base, carro, odometro };
  }
  throw new Error("Tipo de registro não liberado.");
}
export function mesmoRegistro(registro, esperado) {
  return Boolean(registro) && Object.entries(esperado).every(([chave, valor]) =>
    typeof valor === "number" ? registro[chave] != null && Number(registro[chave]) === valor
      : registro[chave] === valor);
}
export async function salvarRegistroFrota(cliente, id, registro) {
  const { data, error } = await cliente.from("frota_registros").insert({ id, ...registro }).select("id").single();
  if (!error && data?.id === id) return id;
  if (error?.code === "23505") {
    const { data: anterior, error: falha } = await cliente.from("frota_registros").select("*").eq("id",id).maybeSingle();
    if (!falha && mesmoRegistro(anterior, { id, ...registro })) return id;
  }
  throw error || new Error("Não foi possível confirmar o registro.");
}
