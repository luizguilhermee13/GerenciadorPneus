import { useState, useEffect } from "react";
import { supabase } from "../../services/supabaseClient";
import {
  ChevronDown,
  FileText,
  Loader2,
  Search,
  Calendar,
  Edit2,
  CheckCircle2,
  AlertCircle,
} from "lucide-react";

function ColetasFeitas() {
  const [coletas, setColetas] = useState([]);
  const [loading, setLoading] = useState(true);
  const [abertas, setAbertas] = useState({});
  const [busca, setBusca] = useState("");
  const [editandoItem, setEditandoItem] = useState(null);

  useEffect(() => {
    buscarColetas();
  }, []);

  const buscarColetas = async () => {
    try {
      setLoading(true);
      const { data: coletasData, error: coletasError } = await supabase
        .from("coletas")
        .select("*, itens_coleta(*)")
        .order("data_envio", { ascending: false });

      if (coletasError) throw coletasError;

      // Adicionando nomes fictícios caso não venham do join (ajuste conforme seu banco)
      const formatadas = coletasData.map((c) => {
        const total = c.itens_coleta?.length || 0;
        const entregues =
          c.itens_coleta?.filter((i) => i.status_item === "ENTREGUE").length ||
          0;
        return {
          ...c,
          total,
          entregues,
          isCompleto: total > 0 && total === entregues,
        };
      });

      setColetas(formatadas);
    } catch (err) {
      console.error("Erro:", err);
    } finally {
      setLoading(false);
    }
  };

  const salvarEdicao = async (itemId, campo, novoValor) => {
    try {
      const { error } = await supabase
        .from("itens_coleta")
        .update({ [campo]: novoValor.toUpperCase() })
        .eq("id", itemId);

      if (error) throw error;

      setColetas((prev) =>
        prev.map((c) => ({
          ...c,
          itens_coleta: c.itens_coleta.map((i) =>
            i.id === itemId ? { ...i, [campo]: novoValor.toUpperCase() } : i,
          ),
        })),
      );
      setEditandoItem(null);
    } catch (err) {
      alert("Erro ao atualizar: " + err.message);
    }
  };

  const formatarMoeda = (valor) =>
    new Intl.NumberFormat("pt-BR", {
      style: "currency",
      currency: "BRL",
    }).format(valor || 0);

  const formatarData = (dataStr) => {
    if (!dataStr) return "---";
    return new Date(dataStr).toLocaleDateString("pt-BR", { timeZone: "UTC" });
  };

  const coletasFiltradas = coletas.filter((coleta) => {
    const termo = busca.toLowerCase();
    const matchFogo = coleta.itens_coleta?.some((i) =>
      i.numero_fogo?.toLowerCase().includes(termo),
    );
    return (
      coleta.numero_nota?.toLowerCase().includes(termo) ||
      formatarData(coleta.data_envio).includes(termo) ||
      matchFogo
    );
  });

  if (loading)
    return (
      <div className="flex flex-col items-center justify-center min-h-screen bg-slate-50">
        <Loader2 className="animate-spin text-blue-600 mb-4" size={48} />
        <p className="text-slate-500 font-black uppercase text-sm tracking-widest">
          Carregando Histórico...
        </p>
      </div>
    );

  return (
    <div className="p-4 md:p-8 bg-slate-100 min-h-screen font-sans text-slate-800">
      <div className="max-w-[1700px] mx-auto">
        {/* HEADER COM BUSCA */}
        <div className="flex flex-col lg:flex-row justify-between items-start lg:items-center gap-6 mb-10">
          <div>
            <h1 className="text-3xl font-black flex items-center gap-3 uppercase tracking-tighter text-slate-900">
              <FileText className="text-blue-600" size={36} /> Relatório de
              Coletas
            </h1>
          </div>
          <div className="relative w-full max-w-2xl group">
            <Search
              className="absolute left-4 top-1/2 -translate-y-1/2 text-slate-400 group-focus-within:text-blue-600 transition-colors"
              size={20}
            />
            <input
              type="text"
              placeholder="Filtrar por Nota, Data ou Nº de Fogo..."
              className="w-full pl-12 pr-4 py-4 bg-white border border-slate-200 rounded-3xl shadow-sm focus:ring-4 ring-blue-500/10 outline-none transition-all font-bold"
              value={busca}
              onChange={(e) => setBusca(e.target.value)}
            />
          </div>
        </div>

        {/* LISTAGEM */}
        <div className="space-y-6">
          {coletasFiltradas.map((coleta) => (
            <div
              key={coleta.id}
              className="bg-white rounded-[2.5rem] shadow-sm border border-slate-200 overflow-hidden"
            >
              {/* INFO GERAL (CABEÇALHO) */}
              <div
                onClick={() =>
                  setAbertas((prev) => ({
                    ...prev,
                    [coleta.id]: !prev[coleta.id],
                  }))
                }
                className="p-8 cursor-pointer hover:bg-slate-50 transition-colors flex flex-wrap items-center justify-between gap-8"
              >
                <div className="grid grid-cols-2 md:grid-cols-5 flex-1 gap-8">
                  <div>
                    <p className="text-[10px] font-black text-slate-400 uppercase tracking-widest mb-1">
                      Nº Nota
                    </p>
                    <p className="text-lg font-black text-blue-700">
                      {coleta.numero_nota || "S/N"}
                    </p>
                  </div>
                  <div>
                    <p className="text-[10px] font-black text-slate-400 uppercase tracking-widest mb-1">
                      Data Envio
                    </p>
                    <p className="text-lg font-bold">
                      {formatarData(coleta.data_envio)}
                    </p>
                  </div>
                  <div>
                    <p className="text-[10px] font-black text-slate-400 uppercase tracking-widest mb-1">
                      Reformadora
                    </p>
                    <p className="text-lg font-bold text-slate-700 uppercase">
                      {coleta.id_reformadora === 1
                        ? "Reformadora A"
                        : "Reformadora B"}
                    </p>
                  </div>
                  <div>
                    <p className="text-[10px] font-black text-slate-400 uppercase tracking-widest mb-1">
                      Status
                    </p>
                    <div className="flex items-center gap-2">
                      {coleta.isCompleto ? (
                        <span className="bg-green-100 text-green-700 text-[10px] px-3 py-1 rounded-full font-black flex items-center gap-1">
                          <CheckCircle2 size={12} /> CONCLUÍDA
                        </span>
                      ) : (
                        <span className="bg-amber-100 text-amber-700 text-[10px] px-3 py-1 rounded-full font-black flex items-center gap-1">
                          <AlertCircle size={12} /> EM ABERTO
                        </span>
                      )}
                    </div>
                  </div>
                  <div>
                    <p className="text-[10px] font-black text-slate-400 uppercase tracking-widest mb-1">
                      Progresso Retorno
                    </p>
                    <p
                      className={`text-lg font-black ${coleta.isCompleto ? "text-green-600" : "text-slate-800"}`}
                    >
                      {coleta.isCompleto
                        ? "COMPLETO"
                        : `${coleta.entregues}/${coleta.total}`}
                    </p>
                  </div>
                </div>
                <div
                  className={`transition-transform ${abertas[coleta.id] ? "rotate-180" : ""}`}
                >
                  <ChevronDown className="text-slate-300" size={32} />
                </div>
              </div>

              {/* DETALHES (TABELA) */}
              {abertas[coleta.id] && (
                <div className="px-8 pb-8 border-t border-slate-50">
                  <div className="overflow-x-auto mt-6 rounded-3xl border border-slate-100">
                    <table className="w-full text-left border-collapse">
                      <thead>
                        <tr className="bg-slate-900 text-slate-400 text-[10px] font-black uppercase tracking-tighter">
                          <th className="p-4">Pos</th>
                          <th className="p-4">Medida</th>
                          <th className="p-4">Marca</th>
                          <th className="p-4">Desenho (Mod)</th>
                          <th className="p-4">Nº Fogo</th>
                          <th className="p-4">Dot</th>
                          <th className="p-4">Vida</th>
                          <th className="p-4">Sulco</th>
                          <th className="p-4">Motivo</th>
                          <th className="p-4">Preço</th>
                          <th className="p-4">Data Entrega</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-50">
                        {coleta.itens_coleta?.map((item, idx) => (
                          <tr
                            key={item.id}
                            className={`text-[11px] font-bold hover:bg-slate-50 transition-colors ${item.status_item === "ENTREGUE" ? "bg-green-50/30" : ""}`}
                          >
                            <td className="p-4 text-slate-300">{idx + 1}</td>
                            <td className="p-4 text-slate-700 uppercase">
                              {item.medida}
                            </td>
                            <td className="p-4 text-slate-500 uppercase">
                              {item.marca}
                            </td>
                            <td className="p-4 text-slate-700 uppercase">
                              {item.modelo || item.desenho}
                            </td>

                            {/* NÚMERO DE FOGO EDITÁVEL */}
                            <td className="p-4">
                              {editandoItem?.id === item.id &&
                              editandoItem?.campo === "numero_fogo" ? (
                                <input
                                  autoFocus
                                  className="border border-blue-500 rounded px-1 py-0.5 w-20 outline-none shadow-sm"
                                  defaultValue={item.numero_fogo}
                                  onBlur={(e) =>
                                    salvarEdicao(
                                      item.id,
                                      "numero_fogo",
                                      e.target.value,
                                    )
                                  }
                                />
                              ) : (
                                <div
                                  className="flex items-center gap-1 group cursor-pointer"
                                  onClick={() =>
                                    setEditandoItem({
                                      id: item.id,
                                      campo: "numero_fogo",
                                    })
                                  }
                                >
                                  <span className="text-blue-600 font-black">
                                    {item.numero_fogo}
                                  </span>
                                  <Edit2
                                    size={10}
                                    className="opacity-0 group-hover:opacity-100 text-slate-400"
                                  />
                                </div>
                              )}
                            </td>

                            {/* DOT EDITÁVEL */}
                            <td className="p-4">
                              {editandoItem?.id === item.id &&
                              editandoItem?.campo === "dot" ? (
                                <input
                                  autoFocus
                                  className="border border-blue-500 rounded px-1 py-0.5 w-16 outline-none shadow-sm font-mono"
                                  defaultValue={item.dot}
                                  onBlur={(e) =>
                                    salvarEdicao(item.id, "dot", e.target.value)
                                  }
                                />
                              ) : (
                                <div
                                  className="flex items-center gap-1 group cursor-pointer"
                                  onClick={() =>
                                    setEditandoItem({
                                      id: item.id,
                                      campo: "dot",
                                    })
                                  }
                                >
                                  <span className="text-slate-500 font-mono">
                                    {item.dot || "---"}
                                  </span>
                                  <Edit2
                                    size={10}
                                    className="opacity-0 group-hover:opacity-100 text-slate-400"
                                  />
                                </div>
                              )}
                            </td>

                            <td className="p-4 text-blue-700">
                              {item.vida || "1ª"}
                            </td>
                            <td className="p-4">{item.sulco}mm</td>
                            <td className="p-4 italic text-slate-500">
                              {item.motivo_saida || "REFORMA"}
                            </td>
                            <td className="p-4 text-emerald-600 font-black">
                              {formatarMoeda(item.valor_reforma)}
                            </td>
                            <td className="p-4 text-slate-500">
                              {formatarData(item.data_entrega)}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

export default ColetasFeitas;
