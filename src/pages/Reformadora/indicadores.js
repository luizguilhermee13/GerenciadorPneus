export function calcularIndicadores(dataEnvio, dataEntrega, pendentesAnteriores, mesSelecionado, anoSelecionado) {
  const totalColetados = dataEnvio.length;
  const totalEntregues = dataEntrega.length;
  const qtdPendentesAnteriores = pendentesAnteriores.length;

  // Financeiro
  const custoReal = dataEntrega.reduce(
    (acc, curr) => acc + (Number(curr.valor_reforma) || 0),
    0,
  );
  const custoEnviadoMes = dataEnvio.reduce(
    (acc, curr) => acc + (Number(curr.valor_reforma) || 0),
    0,
  );
  const valorPendentesAnteriores = pendentesAnteriores.reduce(
    (acc, curr) => acc + (Number(curr.valor_reforma) || 0),
    0,
  );
  const previsaoTotal = valorPendentesAnteriores + custoEnviadoMes;

  // Gráfico Financeiro
  const dadosFinan = [
    { name: "Real", valor: custoReal, fill: "#10b981" },
    { name: "Previsão", valor: previsaoTotal, fill: "#3b82f6" },
  ];

  // Gráfico Quantidades (Agora com Pendentes)
  const dadosQtd = [
    { name: "Coletados", qtd: totalColetados, fill: "#1e293b" },
    { name: "Entregues", qtd: totalEntregues, fill: "#10b981" },
    { name: "Pendentes", qtd: qtdPendentesAnteriores, fill: "#f59e0b" },
  ];

  // Medidas
  const dadosMedidas = [
    {
      name: "295/80R22,5",
      quantidade: dataEnvio.filter((i) => i.medida?.includes("295")).length,
    },
    {
      name: "275/80R22,5",
      quantidade: dataEnvio.filter((i) => i.medida?.includes("275")).length,
    },
    {
      name: "215/75R17,5",
      quantidade: dataEnvio.filter((i) => i.medida?.includes("215")).length,
    },
  ];

  const motivos = {
    reformas: dataEnvio.filter((i) => i.motivo_saida === "REFORMA").length,
    consertos: dataEnvio.filter((i) => i.motivo_saida === "CONSERTO").length,
    recusados: dataEnvio.filter((i) => i.status_item === "RECUSADO").length,
    reclamados: dataEnvio.filter((i) =>
      ["GARANTIA", "RECLAMACAO"].includes(i.motivo_saida),
    ).length,
  };

  const dadosPizza = [
    { name: "Reformas", value: motivos.reformas },
    { name: "Consertos", value: motivos.consertos },
    { name: "Recusados", value: motivos.recusados },
    { name: "Reclamações", value: motivos.reclamados },
  ];

  // ISO dates contain the bucket already; count each item once instead of rescanning per day.
  const anual = mesSelecionado === 0;
  const tamanho = anual ? 12 : new Date(anoSelecionado, mesSelecionado, 0).getDate();
  function frequencias(dados, extrairData) {
    const contagens = Array(tamanho).fill(0);
    for (const item of dados) {
      const data = extrairData(item);
      if (!data) continue;
      const indice = Number(data.slice(anual ? 5 : 8, anual ? 7 : 10)) - 1;
      if (indice >= 0 && indice < tamanho) contagens[indice]++;
    }
    return contagens;
  }
  const enviadosPorData = frequencias(dataEnvio, item => item.coletas?.data_envio);
  const entreguesPorData = frequencias(dataEntrega, item => item.data_entrega);
  const dadosEvolucao = enviadosPorData.map((coletados, i) => ({
    name: String(i + 1), coletados, entregues: entreguesPorData[i],
  }));

  return {
    totalColetados,
    totalEntregues,
    qtdPendentesAnteriores,
    custoReal,
    previsaoTotal,
    valorPendentesAnteriores,
    dadosPizza,
    dadosEvolucao,
    dadosMedidas,
    dadosFinan,
    dadosQtd,
  };
}
