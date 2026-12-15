import React, { useState, useEffect } from "react";
import { aviso, obter, todas } from "../../services/dadosFrota";
import { supabase } from "../../services/supabaseClient";
import { Save, Loader2, CheckSquare, Square, Search } from "lucide-react";

function AtualizarColeta({ operador }) {
  const [itensPendentes, setItensPendentes] = useState([]);
  const [selecionados, setSelecionados] = useState([]);
  const [erroConsulta, setErroConsulta] = useState("");
  const [loading, setLoading] = useState(true);
  const [busca, setBusca] = useState("");
  const [edicoesItens, setEdicoesItens] = useState({});
  const [entregaInfo, setEntregaInfo] = useState({
    dataEntrega: new Date().toISOString().split("T")[0],
    garagemDestino: "2",
  });

  useEffect(() => {
    buscarPendentes();
  }, []);

  const buscarPendentes = async () => {
    try {
      setLoading(true);
    setErroConsulta("");
      const data = await todas("itens_coleta", "*,coletas(numero_nota,data_envio)", q => q.eq("status_item","NA REFORMADORA"));
      setItensPendentes(data || []);
    } catch (err) {
      console.error(err);
      setErroConsulta("Não foi possível consultar os pneus pendentes.");
    } finally {
      setLoading(false);
    }
  };

  const aplicarRegrasAutomaticas = (item, motivo) => {
    let sulco = 0;
    let valor = 0;

    if (motivo === "REFORMA") {
      sulco = 15;
      valor = item.medida?.includes("215") ? 365 : 525;
    } else if (motivo === "CONSERTO") {
      sulco = 7;
      valor = 100; // Alterado de 120 para 100 conforme solicitado
    } else if (motivo === "RECUSADO") {
      sulco = 0;
      valor = 0;
    }

    return { sulco, valor };
  };

  const toggleSelecao = (item) => {
    const isSelected = selecionados.includes(item.id);
    if (!isSelected) {
      const motivoPadrao =
        edicoesItens[item.id]?.motivo || item.motivo_saida || "REFORMA";
      const regras = aplicarRegrasAutomaticas(item, motivoPadrao);
      setEdicoesItens((prev) => ({
        ...prev,
        [item.id]: { ...prev[item.id], motivo: motivoPadrao, ...regras },
      }));
      setSelecionados([...selecionados, item.id]);
    } else {
      setSelecionados(selecionados.filter((id) => id !== item.id));
    }
  };

  const atualizarEdicaoLocal = (id, campo, valor) => {
    const item = itensPendentes.find((i) => i.id === id);
    setEdicoesItens((prev) => {
      const novoEstado = { ...prev, [id]: { ...prev[id], [campo]: valor } };
      if (campo === "motivo") {
        const regras = aplicarRegrasAutomaticas(item, valor);
        novoEstado[id] = { ...novoEstado[id], ...regras };
      }
      return novoEstado;
    });
  };

  const [feedback, setFeedback] = useState(null);

  const confirmarEntrega = async () => {
    if (!operador || !selecionados.length || loading) return;
    if (!window.confirm(`Confirmar retorno de ${selecionados.length} pneus?`)) return;
    setLoading(true);
    setFeedback(null);
    try {
      const linhas = selecionados.map(id => ({
        id, motivo: edicoesItens[id]?.motivo, valor: edicoesItens[id]?.valor, sulco: edicoesItens[id]?.sulco,
      }));
      await obter(supabase.rpc("receber_coleta_frota", {
        p_linhas: linhas, p_data: entregaInfo.dataEntrega, p_destino: entregaInfo.garagemDestino,
      }));
      setFeedback({ mensagem: "Retorno registrado." });
      setSelecionados([]);
      setEdicoesItens({});
      await buscarPendentes();
    } catch (error) {
      setFeedback({ erro: aviso(error) });
    } finally {
      setLoading(false);
    }
  };

  const itensFiltrados = itensPendentes.filter(
    (i) =>
      i.numero_fogo?.toLowerCase().includes(busca.toLowerCase()) ||
      i.coletas?.numero_nota?.toLowerCase().includes(busca.toLowerCase()),
  );

  return (
    <div className="p-6 bg-slate-100 min-h-screen font-sans">
      <div className="max-w-[1400px] mx-auto">
        {/* Header Profissional */}
        <div className="bg-white p-5 rounded-3xl shadow-sm border border-slate-200 mb-6 flex flex-wrap justify-between items-center gap-4">
          <div>
            <h1 className="text-2xl font-black text-slate-800 tracking-tight">
              RETORNO DE COLETA
            </h1>
            <p className="text-slate-400 text-xs font-bold uppercase tracking-wider">
              Gestão de pneus em reformadora
            </p>
          </div>

          <div className="flex items-center gap-3 bg-slate-50 p-2 rounded-2xl border">
            <input
              type="date"
              className="bg-white border border-slate-200 p-2 rounded-xl font-bold text-xs outline-none focus:ring-2 ring-blue-500/20"
              value={entregaInfo.dataEntrega}
              onChange={(e) =>
                setEntregaInfo({ ...entregaInfo, dataEntrega: e.target.value })
              }
            />
            <select
              className="bg-white border border-slate-200 p-2 rounded-xl font-bold text-xs outline-none focus:ring-2 ring-blue-500/20"
              value={entregaInfo.garagemDestino}
              onChange={(e) =>
                setEntregaInfo({
                  ...entregaInfo,
                  garagemDestino: e.target.value,
                })
              }
            >
              <option value="1">SÃO FRANCISCO</option>
              <option value="2">VITORINO</option>
              <option value="3">BANDEIRANTES</option>
              <option value="SUCATA">PILHA SUCATA</option>
            </select>
            <button
              onClick={confirmarEntrega}
              disabled={!operador || loading || !selecionados.length}
              className="bg-blue-600 hover:bg-blue-700 disabled:bg-slate-300 text-white font-black px-6 py-2.5 rounded-xl flex items-center gap-2 uppercase text-xs transition-all shadow-lg shadow-blue-500/20"
            >
              {loading ? (
                <Loader2 className="animate-spin" size={16} />
              ) : (
                <Save size={16} />
              )}
              Receber ({selecionados.length})
            </button>
          </div>
        </div>

        {feedback && <p className={feedback.erro ? "fleet-error" : "fleet-panel"} role={feedback.erro ? "alert" : "status"}>
          {feedback.erro || feedback.mensagem}
        </p>}
        {/* Busca */}
        <div className="mb-6 relative group">
          <Search
            className="absolute left-4 top-1/2 -translate-y-1/2 text-slate-400 group-focus-within:text-blue-500 transition-colors"
            size={20}
          />
          <input
            type="text"
            placeholder="Buscar por número de fogo ou nota de coleta..."
            className="w-full bg-white border border-slate-200 py-4 pl-12 pr-4 rounded-2xl shadow-sm outline-none focus:ring-4 ring-blue-500/10 font-medium transition-all"
            value={busca}
            onChange={(e) => setBusca(e.target.value)}
          />
        </div>

        {/* Tabela Estilizada */}
        <div className="bg-white rounded-3xl border border-slate-200 shadow-xl overflow-hidden">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="bg-slate-50 text-slate-500 font-bold uppercase text-[10px] tracking-widest border-b border-slate-100">
                <th className="px-6 py-4 w-16 text-center">Sel.</th>
                <th className="px-6 py-4">
                  Informações do Pneu (Fogo / DOT / Medida / Nota)
                </th>
                <th className="px-6 py-4 w-40 text-center">Motivo</th>
                <th className="px-6 py-4 w-44 text-center">Valor Total</th>
                <th className="px-6 py-4 w-28 text-center">Sulco (mm)</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-50">
              {itensFiltrados.map((item) => {
                const isSelected = selecionados.includes(item.id);
                const edicao = edicoesItens[item.id] || {};
                const motivo = edicao.motivo || item.motivo_saida || "REFORMA";
                const valor = edicao.valor ?? item.valor_reforma;
                const sulco = edicao.sulco ?? item.sulco;

                return (
                  <tr
                    key={item.id}
                    className={`transition-colors ${isSelected ? "bg-blue-50/40" : "hover:bg-slate-50/80"}`}
                  >
                    <td
                      className="px-6 py-4 text-center cursor-pointer"
                      onClick={() => operador && toggleSelecao(item)}
                    >
                      {isSelected ? (
                        <div className="bg-blue-600 rounded-lg p-1 inline-block">
                          <CheckSquare className="text-white" size={18} />
                        </div>
                      ) : (
                        <Square className="text-slate-300 mx-auto" size={22} />
                      )}
                    </td>
                    <td className="px-6 py-4">
                      <div className="flex items-center gap-3">
                        <span className="font-black text-slate-700 text-base">
                          {item.empresa_pneu ? item.empresa_pneu + " / " : ""}{item.numero_fogo}
                        </span>
                        <div className="h-4 w-[1px] bg-slate-200 mx-1"></div>
                        <span className="bg-amber-50 text-amber-700 px-2 py-1 rounded-md font-bold text-[10px] border border-amber-100">
                          DOT: {item.dot || "---"}
                        </span>
                        <span className="text-slate-500 font-bold text-[11px]">
                          {item.medida}
                        </span>
                        <span className="text-blue-600 font-black bg-blue-50 px-2 py-1 rounded-md text-[10px] border border-blue-100">
                          Nº {item.coletas?.numero_nota || "S/N"}
                        </span>
                      </div>
                    </td>
                    <td className="px-6 py-4">
                      <select
                        disabled={!isSelected}
                        value={motivo}
                        onChange={(e) =>
                          atualizarEdicaoLocal(
                            item.id,
                            "motivo",
                            e.target.value,
                          )
                        }
                        className={`w-full p-2 border rounded-xl font-bold uppercase text-[10px] outline-none transition-all ${isSelected ? "bg-white border-blue-200 shadow-sm" : "bg-slate-50 border-transparent text-slate-400"}`}
                      >
                        <option value="REFORMA">REFORMA</option>
                        <option value="CONSERTO">CONSERTO</option>
                        <option value="RECUSADO">RECUSADO</option>
                        <option value="RECLAMAÇÃO">RECLAMAÇÃO</option>
                      </select>
                    </td>
                    <td className="px-6 py-4 text-center">
                      {item.medida?.includes("275") && motivo === "REFORMA" ? (
                        <select
                          disabled={!isSelected}
                          value={valor}
                          onChange={(e) =>
                            atualizarEdicaoLocal(
                              item.id,
                              "valor",
                              parseFloat(e.target.value),
                            )
                          }
                          className="w-full p-2 border border-emerald-200 rounded-xl text-emerald-600 font-black bg-emerald-50 text-xs outline-none"
                        >
                          <option value={525}>R$ 525,00</option>
                          <option value={635}>R$ 635,00</option>
                        </select>
                      ) : (
                        <div
                          className={`font-black text-sm px-3 py-2 rounded-xl inline-block ${valor > 0 ? "text-emerald-600 bg-emerald-50" : "text-slate-400 bg-slate-100"}`}
                        >
                          R$ {parseFloat(valor || 0).toFixed(2)}
                        </div>
                      )}
                    </td>
                    <td className="px-6 py-4 text-center">
                      <div className="flex items-center justify-center gap-1">
                        <input
                          type="number"
                          disabled={!isSelected}
                          value={sulco || ""}
                          onChange={(e) =>
                            atualizarEdicaoLocal(
                              item.id,
                              "sulco",
                              e.target.value,
                            )
                          }
                          className={`w-14 p-2 text-center font-black rounded-xl text-sm transition-all ${isSelected ? "bg-white border border-blue-200 shadow-inner" : "bg-transparent border-transparent text-slate-400"}`}
                        />
                        <span className="text-[10px] font-bold text-slate-400 uppercase">
                          mm
                        </span>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>

          {erroConsulta && <p role="alert" className="fleet-error">{erroConsulta}</p>}
          {!loading && !erroConsulta && itensFiltrados.length === 0 && (
            <div className="p-20 text-center">
              <p className="text-slate-400 font-bold uppercase tracking-widest text-xs">
                Nenhum pneu pendente encontrado
              </p>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

export default AtualizarColeta;
