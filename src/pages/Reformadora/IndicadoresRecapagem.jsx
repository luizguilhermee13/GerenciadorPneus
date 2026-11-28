import { useState, useEffect, useMemo } from "react";
import { supabase } from "../../services/supabaseClient";
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
  PieChart,
  Pie,
  Cell,
  AreaChart,
  Area,
} from "recharts";
import {
  LayoutDashboard,
  TrendingUp,
  CheckCircle2,
  Truck,
  DollarSign,
  Loader2,
  Layers,
  Package,
  History,
} from "lucide-react";

function IndicadoresRecapagem() {
  const [dataEnvio, setDataEnvio] = useState([]);
  const [dataEntrega, setDataEntrega] = useState([]);
  const [pendentesAnteriores, setPendentesAnteriores] = useState([]);
  const [erroConsulta, setErroConsulta] = useState("");
  const [loading, setLoading] = useState(true);

  const [anoSelecionado, setAnoSelecionado] = useState(
    new Date().getFullYear(),
  );
  const [mesSelecionado, setMesSelecionado] = useState(
    new Date().getMonth() + 1,
  );

  const COLORS = ["#3b82f6", "#10b981", "#f59e0b", "#ef4444", "#8b5cf6"];
  const mesesNomes = [
    "Ano Completo",
    "Janeiro",
    "Fevereiro",
    "Março",
    "Abril",
    "Maio",
    "Junho",
    "Julho",
    "Agosto",
    "Setembro",
    "Outubro",
    "Novembro",
    "Dezembro",
  ];

  useEffect(() => {
    let ativo = true;

    async function buscarDadosIndicadores() {
      try {
        setLoading(true);
        let dataInicio, dataFim;

        if (mesSelecionado === 0) {
          dataInicio = `${anoSelecionado}-01-01`;
          dataFim = `${anoSelecionado}-12-31`;
        } else {
          const ultimoDia = new Date(anoSelecionado, mesSelecionado, 0).getDate();
          const mesFormatado = mesSelecionado.toString().padStart(2, "0");
          dataInicio = `${anoSelecionado}-${mesFormatado}-01`;
          dataFim = `${anoSelecionado}-${mesFormatado}-${ultimoDia}`;
        }

        const { data: enviados, error: erroEnvios } = await supabase
          .from("itens_coleta")
          .select(`*, coletas!inner(data_envio)`)
          .gte("coletas.data_envio", dataInicio)
          .lte("coletas.data_envio", dataFim);

        const { data: entregues, error: erroEntregas } = await supabase
          .from("itens_coleta")
          .select(`*, coletas(data_envio)`)
          .gte("data_entrega", dataInicio)
          .lte("data_entrega", dataFim)
          .eq("status_item", "ENTREGUE");

        const { data: pendentes, error: erroPendentes } = await supabase
          .from("itens_coleta")
          .select(`*, coletas!inner(data_envio)`)
          .lt("coletas.data_envio", dataInicio)
          .or(`data_entrega.gte.${dataInicio},data_entrega.is.null`)
          .neq("status_item", "RECUSADO");

        if (!ativo) return;
        const erro = erroEnvios || erroEntregas || erroPendentes;
        if (erro) throw erro;
        setErroConsulta("");
        setDataEnvio(enviados || []);
        setDataEntrega(entregues || []);
        setPendentesAnteriores(pendentes || []);
      } catch (err) {
        if (ativo) {
          console.error("Erro ao consultar indicadores:", err);
          setErroConsulta("Não foi possível carregar os indicadores do período.");
        }
      } finally {
        if (ativo) setLoading(false);
      }
    }

    buscarDadosIndicadores();
    return () => { ativo = false; };
  }, [anoSelecionado, mesSelecionado]);

  const stats = useMemo(() => {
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

    const dadosEvolucao = Array.from(
      {
        length:
          mesSelecionado === 0
            ? 12
            : new Date(anoSelecionado, mesSelecionado, 0).getDate(),
      },
      (_, i) => {
        const label = (i + 1).toString();
        return {
          name: label,
          coletados: dataEnvio.filter(
            (d) =>
              (mesSelecionado === 0
                ? new Date(d.coletas.data_envio).getUTCMonth()
                : new Date(d.coletas.data_envio).getUTCDate()) ===
              (mesSelecionado === 0 ? i : i + 1),
          ).length,
          entregues: dataEntrega.filter(
            (d) =>
              (mesSelecionado === 0
                ? new Date(d.data_entrega).getUTCMonth()
                : new Date(d.data_entrega).getUTCDate()) ===
              (mesSelecionado === 0 ? i : i + 1),
          ).length,
        };
      },
    );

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
  }, [
    dataEnvio,
    dataEntrega,
    pendentesAnteriores,
    mesSelecionado,
    anoSelecionado,
  ]);

  if (loading)
    return (
      <div className="flex h-screen items-center justify-center">
        <Loader2 className="animate-spin text-blue-600" size={48} />
      </div>
    );

  return (
    <div className="p-4 md:p-8 bg-slate-50 min-h-screen font-sans">
      <div className="max-w-[1600px] mx-auto">
        {/* HEADER */}
        <div className="flex justify-between items-center mb-10 bg-white p-4 rounded-3xl border shadow-sm">
          <h1 className="text-2xl font-black text-slate-800 flex items-center gap-3 uppercase">
            <LayoutDashboard className="text-blue-600" /> Indicadores Recapagem
          </h1>
          <div className="flex gap-2">
            <select
              value={anoSelecionado}
              onChange={(e) => setAnoSelecionado(Number(e.target.value))}
              className="font-bold border-none bg-slate-100 rounded-xl"
            >
              {[2024, 2025, 2026].map((a) => (
                <option key={a} value={a}>
                  {a}
                </option>
              ))}
            </select>
            <select
              value={mesSelecionado}
              onChange={(e) => setMesSelecionado(Number(e.target.value))}
              className="font-bold border-none bg-slate-100 rounded-xl"
            >
              {mesesNomes.map((m, i) => (
                <option key={i} value={i}>
                  {m}
                </option>
              ))}
            </select>
          </div>
        </div>

        {erroConsulta ? (
          <p role="alert" className="fleet-error">{erroConsulta}</p>
        ) : (
          <>
            {/* CARDS KPI - AGORA COM QTD PENDENTE */}
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-4 mb-10">
              <CardStats
                title="Gasto Real (Entregue)"
                value={stats.custoReal.toLocaleString("pt-BR", {
                  style: "currency",
                  currency: "BRL",
                })}
                icon={<CheckCircle2 />}
                color="bg-emerald-500"
              />
              <CardStats
                title="Previsão Financeira"
                value={stats.previsaoTotal.toLocaleString("pt-BR", {
                  style: "currency",
                  currency: "BRL",
                })}
                icon={<TrendingUp />}
                color="bg-blue-600"
              />
              <CardStats
                title="Saldo Anterior (R$)"
                value={stats.valorPendentesAnteriores.toLocaleString("pt-BR", {
                  style: "currency",
                  currency: "BRL",
                })}
                icon={<Layers />}
                color="bg-orange-500"
              />
              <CardStats
                title="Pneus Coletados"
                value={stats.totalColetados}
                icon={<Truck />}
                color="bg-slate-800"
              />
              <CardStats
                title="Pneus Entregues"
                value={stats.totalEntregues}
                icon={<Package />}
                color="bg-emerald-600"
              />
              <CardStats
                title="Pneus Pendentes"
                value={stats.qtdPendentesAnteriores}
                icon={<History />}
                color="bg-amber-500"
              />
            </div>

            {/* GRÁFICOS COMPARATIVOS */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
              <div className="bg-white p-8 rounded-[32px] shadow-sm border">
                <h3 className="text-lg font-black text-slate-800 uppercase mb-6 flex items-center gap-2">
                  <DollarSign className="text-emerald-500" /> Financeiro: Real vs
                  Previsão
                </h3>
                <div className="h-[300px]">
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={stats.dadosFinan}>
                      <CartesianGrid
                        strokeDasharray="3 3"
                        vertical={false}
                        stroke="#f1f5f9"
                      />
                      <XAxis
                        dataKey="name"
                        axisLine={false}
                        tickLine={false}
                        tick={{ fontWeight: "bold" }}
                      />
                      <YAxis hide />
                      <Tooltip
                        formatter={(v) =>
                          v.toLocaleString("pt-BR", {
                            style: "currency",
                            currency: "BRL",
                          })
                        }
                      />
                      <Bar dataKey="valor" radius={[12, 12, 0, 0]} barSize={80} />
                    </BarChart>
                  </ResponsiveContainer>
                </div>
              </div>

              <div className="bg-white p-8 rounded-[32px] shadow-sm border">
                <h3 className="text-lg font-black text-slate-800 uppercase mb-6 flex items-center gap-2">
                  <Package className="text-blue-500" /> Fluxo de Pneus: Coleta x
                  Entrega x Pendente
                </h3>
                <div className="h-[300px]">
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={stats.dadosQtd}>
                      <CartesianGrid
                        strokeDasharray="3 3"
                        vertical={false}
                        stroke="#f1f5f9"
                      />
                      <XAxis
                        dataKey="name"
                        axisLine={false}
                        tickLine={false}
                        tick={{ fontWeight: "bold" }}
                      />
                      <YAxis hide />
                      <Tooltip />
                      <Bar dataKey="qtd" radius={[12, 12, 0, 0]} barSize={60} />
                    </BarChart>
                  </ResponsiveContainer>
                </div>
              </div>
            </div>

            {/* EVOLUÇÃO E MOTIVOS */}
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-8 mb-8">
              <div className="lg:col-span-2 bg-white p-8 rounded-[32px] shadow-sm border">
                <h3 className="text-xl font-black text-slate-800 uppercase mb-2">
                  Evolução Diária
                </h3>
                <div className="h-[350px]">
                  <ResponsiveContainer width="100%" height="100%">
                    <AreaChart data={stats.dadosEvolucao}>
                      <CartesianGrid
                        strokeDasharray="3 3"
                        vertical={false}
                        stroke="#f1f5f9"
                      />
                      <XAxis dataKey="name" axisLine={false} tickLine={false} />
                      <YAxis axisLine={false} tickLine={false} />
                      <Tooltip />
                      <Area
                        type="monotone"
                        dataKey="coletados"
                        stroke="#3b82f6"
                        fill="#3b82f6"
                        fillOpacity={0.1}
                        strokeWidth={3}
                      />
                      <Area
                        type="monotone"
                        dataKey="entregues"
                        stroke="#10b981"
                        fill="#10b981"
                        fillOpacity={0.1}
                        strokeWidth={3}
                      />
                    </AreaChart>
                  </ResponsiveContainer>
                </div>
              </div>

              <div className="bg-white p-8 rounded-[32px] shadow-sm border">
                <h3 className="text-xl font-black text-slate-800 uppercase mb-8 text-center">
                  Motivos de Saída
                </h3>
                <div className="h-[250px]">
                  <ResponsiveContainer width="100%" height="100%">
                    <PieChart>
                      <Pie
                        data={stats.dadosPizza}
                        innerRadius={60}
                        outerRadius={80}
                        paddingAngle={8}
                        dataKey="value"
                      >
                        {stats.dadosPizza.map((_, index) => (
                          <Cell key={index} fill={COLORS[index % COLORS.length]} />
                        ))}
                      </Pie>
                      <Tooltip />
                    </PieChart>
                  </ResponsiveContainer>
                </div>
                <div className="mt-6 space-y-2">
                  {stats.dadosPizza.map((item, idx) => (
                    <div
                      key={idx}
                      className="flex justify-between items-center border-b pb-1"
                    >
                      <span className="text-xs font-bold text-slate-500 uppercase">
                        {item.name}
                      </span>
                      <span className="font-black text-slate-800">
                        {item.value}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            {/* MEDIDAS */}
            <div className="bg-white p-8 rounded-[32px] shadow-sm border">
              <h3 className="text-xl font-black text-slate-800 uppercase mb-8">
                Volume por Medida
              </h3>
              <div className="h-[300px]">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={stats.dadosMedidas}>
                    <CartesianGrid
                      strokeDasharray="3 3"
                      vertical={false}
                      stroke="#f1f5f9"
                    />
                    <XAxis
                      dataKey="name"
                      axisLine={false}
                      tickLine={false}
                      tick={{ fontWeight: "bold" }}
                    />
                    <YAxis hide />
                    <Tooltip cursor={{ fill: "#f8fafc" }} />
                    <Bar dataKey="quantidade" radius={[10, 10, 0, 0]} barSize={60}>
                      {stats.dadosMedidas.map((_, i) => (
                        <Cell key={i} fill={i === 0 ? "#1e293b" : "#3b82f6"} />
                      ))}
                    </Bar>
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>
          </>
        )}
      </div>
    </div>
  );
}

function CardStats({ title, value, icon, color }) {
  return (
    <div className="bg-white p-6 rounded-[28px] shadow-sm border flex items-center gap-4">
      <div className={`${color} p-4 rounded-2xl text-white`}>{icon}</div>
      <div>
        <p className="text-[10px] font-black text-slate-400 uppercase leading-tight">
          {title}
        </p>
        <p className="text-xl font-black text-slate-800 tracking-tighter">
          {value}
        </p>
      </div>
    </div>
  );
}

export default IndicadoresRecapagem;
