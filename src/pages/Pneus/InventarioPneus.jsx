import React, { useState, useEffect } from "react";
import { supabase } from "../../services/supabaseClient";
import {
  Search,
  X,
  CheckCircle,
  AlertCircle,
  Clipboard,
  Image as ImageIcon,
  Save,
  Filter,
} from "lucide-react";

export default function AuditoriaInventario({ operador = false }) {
  const [carros, setCarros] = useState([]);
  const [errosConsulta, setErrosConsulta] = useState([]);
  const [garagens, setGaragens] = useState([]);
  const [carroSelecionado, setCarroSelecionado] = useState(null);

  const [filtroCarro, setFiltroCarro] = useState("");
  const [garagemAtiva, setGaragemAtiva] = useState("TODAS");

  // Controle de qual inventário está sendo feito
  const [nomeInventario, setNomeInventario] = useState(
    "Inventário 4 - Março/2026",
  );
  const [dataInventario, setDataInventario] = useState(
    new Date().toISOString().split("T")[0],
  );

  const [imagemColada, setImagemColada] = useState(null);
  const [auditoria, setAuditoria] = useState({});

  // Opções de erro para o Select (isso gera o gráfico perfeito depois)
  const opcoesErro = [
    "Duplicado em outro carro",
    "Não encontrado no físico",
    "Número de fogo divergente",
    "Posição invertida no sistema",
    "Pneu não cadastrado",
    "Outros (ver observação)",
  ];

  const posicoes = ["DD", "DE", "TDE", "TDI", "TEE", "TEI"]; // Removido ESTEPE

  useEffect(() => {
    let ativo = true;

    async function carregarInventario() {
      const [consultaCarros, consultaGaragens] = await Promise.allSettled([
        supabase.from("carros").select("*").eq("status", "ATIVO"),
        supabase.from("garagens").select("*"),
      ]);
      if (!ativo) return;

      const erros = [];
      const erroCarros = consultaCarros.status === "rejected"
        ? consultaCarros.reason : consultaCarros.value.error;
      const erroGaragens = consultaGaragens.status === "rejected"
        ? consultaGaragens.reason : consultaGaragens.value.error;

      if (erroCarros) {
        console.error("Erro ao carregar veículos do inventário:", erroCarros);
        erros.push("Não foi possível carregar os veículos do inventário.");
      } else {
        setCarros(consultaCarros.value.data.sort((a, b) =>
          a.numero_carro.localeCompare(b.numero_carro, undefined, { numeric: true }),
        ));
      }

      if (erroGaragens) {
        console.error("Erro ao carregar garagens:", erroGaragens);
        erros.push("Não foi possível carregar as garagens.");
      } else {
        setGaragens(consultaGaragens.value.data);
      }
      setErrosConsulta(erros);
    }

    carregarInventario();
    return () => { ativo = false; };
  }, []);

  const carrosFiltrados = carros.filter((carro) =>
    (garagemAtiva === "TODAS" || String(carro.id_garagem) === String(garagemAtiva)) &&
    carro.numero_carro.includes(filtroCarro),
  );

  const handlePaste = (e) => {
    const item = e.clipboardData.items[0];
    if (item?.type.includes("image")) {
      const blob = item.getAsFile();
      const reader = new FileReader();
      reader.onload = (event) => setImagemColada(event.target.result);
      reader.readAsDataURL(blob);
    }
  };

  const salvarAuditoria = async () => {
    if (!operador) return;
    if (Object.keys(auditoria).length < posicoes.length) {
      return alert(
        "Por favor, informe o status de todas as posições antes de salvar.",
      );
    }

    const { error } = await supabase.from("auditoria_inventario").insert([
      {
        carro_id: carroSelecionado.id,
        data_inventario: dataInventario,
        nome_inventario: nomeInventario,
        detalhes: auditoria,
        status_geral: Object.values(auditoria).every((a) => a.status === "OK")
          ? "COMPATÍVEL"
          : "DIVERGENTE",
      },
    ]);

    if (error) alert("Erro: " + error.message);
    else {
      alert("Auditoria do carro " + carroSelecionado.numero_carro + " salva!");
      setCarroSelecionado(null);
      setImagemColada(null);
      setAuditoria({});
    }
  };

  return (
    <div
      className="min-h-screen bg-slate-50 p-6 font-sans text-slate-900"
      onPaste={handlePaste}
    >
      {!carroSelecionado ? (
        <div className="max-w-6xl mx-auto">
          {/* HEADER E FILTROS */}
          <div className="mb-8 space-y-4">
            <h1 className="text-3xl font-black text-slate-800 uppercase tracking-tight">
              Painel de Auditoria
            </h1>

            {errosConsulta.length > 0 && (
              <p role="alert" className="fleet-error">{errosConsulta.join(" ")}</p>
            )}

            <div className="flex flex-wrap gap-4">
              <div className="bg-white p-4 rounded-[25px] shadow-sm flex-1 flex gap-4 items-center border border-slate-200 min-w-[300px]">
                <Search className="text-slate-400" />
                <input
                  placeholder="Localizar veículo..."
                  className="flex-1 border-none focus:ring-0 font-bold text-lg"
                  onChange={(e) => setFiltroCarro(e.target.value)}
                />
              </div>

              <div className="bg-white p-2 rounded-[25px] shadow-sm border border-slate-200 flex gap-2">
                <button
                  onClick={() => setGaragemAtiva("TODAS")}
                  className={`px-6 py-2 rounded-full font-bold text-sm transition-all ${garagemAtiva === "TODAS" ? "bg-slate-800 text-white" : "text-slate-400 hover:bg-slate-50"}`}
                >
                  TODAS
                </button>
                {garagens.map((g) => (
                  <button
                    key={g.id}
                    onClick={() => setGaragemAtiva(g.id)}
                    className={`px-6 py-2 rounded-full font-bold text-sm transition-all ${String(garagemAtiva) === String(g.id) ? "bg-blue-600 text-white" : "text-slate-400 hover:bg-slate-50"}`}
                  >
                    G{g.id}
                  </button>
                ))}
              </div>
            </div>
          </div>

          {/* GRID DE CARROS */}
          <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
            {carrosFiltrados.map((carro) => (
              <button
                key={carro.id}
                onClick={() => setCarroSelecionado(carro)}
                className="bg-white p-6 rounded-[30px] border-2 border-transparent hover:border-blue-500 hover:shadow-xl transition-all text-center"
              >
                <div className="text-3xl font-black italic text-slate-700">
                  {carro.numero_carro}
                </div>
                <div className="text-[10px] font-bold text-blue-500 mt-1">
                  GARAGEM {carro.id_garagem}
                </div>
              </button>
            ))}
          </div>
        </div>
      ) : (
        /* MODAL DE AUDITORIA */
        <div className="fixed inset-0 bg-slate-900/90 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-[50px] w-full max-w-6xl h-[92vh] flex overflow-hidden shadow-2xl">
            <div className="flex-1 p-10 overflow-y-auto border-r border-slate-100">
              <div className="flex justify-between items-start mb-8">
                <div>
                  <h2 className="text-5xl font-black italic text-slate-800">
                    CARRO {carroSelecionado.numero_carro}
                  </h2>
                  <input
                    value={nomeInventario}
                    onChange={(e) => setNomeInventario(e.target.value)}
                    className="mt-2 text-blue-600 font-bold bg-blue-50 px-4 py-1 rounded-full border-none focus:ring-0 text-sm"
                  />
                </div>
                <button
                  onClick={() => setCarroSelecionado(null)}
                  className="p-3 bg-slate-100 rounded-full hover:bg-red-50 text-slate-400 hover:text-red-500 transition-all"
                >
                  <X />
                </button>
              </div>

              <div className="grid grid-cols-1 gap-4">
                {posicoes.map((pos) => (
                  <div
                    key={pos}
                    className="bg-slate-50 p-5 rounded-[30px] border border-slate-100 flex flex-col gap-4"
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-2xl font-black text-slate-400 w-16">
                        {pos}
                      </span>
                      <div className="flex gap-2">
                        <button
                          onClick={() =>
                            setAuditoria({
                              ...auditoria,
                              [pos]: { status: "OK", motivo: "", obs: "" },
                            })
                          }
                          className={`px-6 py-2 rounded-2xl font-bold flex items-center gap-2 ${auditoria[pos]?.status === "OK" ? "bg-emerald-500 text-white shadow-lg" : "bg-white text-slate-300"}`}
                        >
                          <CheckCircle size={18} /> OK
                        </button>
                        <button
                          onClick={() =>
                            setAuditoria({
                              ...auditoria,
                              [pos]: {
                                status: "ERRO",
                                motivo: auditoria[pos]?.motivo || opcoesErro[0],
                                obs: "",
                              },
                            })
                          }
                          className={`px-6 py-2 rounded-2xl font-bold flex items-center gap-2 ${auditoria[pos]?.status === "ERRO" ? "bg-red-500 text-white shadow-lg" : "bg-white text-slate-300"}`}
                        >
                          <AlertCircle size={18} /> ERRO
                        </button>
                      </div>
                    </div>

                    {auditoria[pos]?.status === "ERRO" && (
                      <div className="flex flex-col md:flex-row gap-3 animate-in fade-in slide-in-from-top-2">
                        <select
                          className="flex-1 bg-white border-none rounded-xl py-3 px-4 font-bold text-slate-600 shadow-sm focus:ring-2 focus:ring-red-200"
                          value={auditoria[pos].motivo}
                          onChange={(e) =>
                            setAuditoria({
                              ...auditoria,
                              [pos]: {
                                ...auditoria[pos],
                                motivo: e.target.value,
                              },
                            })
                          }
                        >
                          {opcoesErro.map((opt) => (
                            <option key={opt} value={opt}>
                              {opt}
                            </option>
                          ))}
                        </select>
                        <input
                          placeholder="Observação detalhada..."
                          className="flex-[2] bg-white border-none rounded-xl py-3 px-4 font-medium shadow-sm focus:ring-2 focus:ring-red-200"
                          value={auditoria[pos].obs}
                          onChange={(e) =>
                            setAuditoria({
                              ...auditoria,
                              [pos]: { ...auditoria[pos], obs: e.target.value },
                            })
                          }
                        />
                      </div>
                    )}
                  </div>
                ))}
              </div>

              {operador ? <button
                onClick={salvarAuditoria}
                className="w-full mt-10 bg-slate-900 text-white py-6 rounded-[30px] font-black text-xl flex items-center justify-center gap-3 hover:bg-blue-600 transition-all shadow-xl"
              >
                <Save /> SALVAR CONFERÊNCIA
              </button> : <p className="fleet-muted" role="status">Perfil Consulta: gravação de conferências não permitida.</p>}
            </div>

            {/* BARRA LATERAL DO PRINT */}
            <div className="w-[380px] bg-slate-50 p-8 flex flex-col border-l border-slate-100">
              <div className="mb-6">
                <label className="block text-[10px] font-black text-slate-400 uppercase mb-1">
                  Data do Inventário
                </label>
                <input
                  type="date"
                  value={dataInventario}
                  onChange={(e) => setDataInventario(e.target.value)}
                  className="w-full bg-white border-none rounded-2xl p-4 font-bold text-slate-700 shadow-sm"
                />
              </div>

              <div className="flex-1 border-4 border-dashed border-slate-200 rounded-[40px] flex flex-col items-center justify-center overflow-hidden bg-white relative">
                {imagemColada ? (
                  <>
                    <img
                      src={imagemColada}
                      alt="Print"
                      className="w-full h-full object-contain p-4"
                    />
                    <button
                      onClick={() => setImagemColada(null)}
                      className="absolute bottom-4 right-4 bg-red-500 text-white p-3 rounded-full shadow-2xl hover:scale-110 transition-transform"
                    >
                      <X size={20} />
                    </button>
                  </>
                ) : (
                  <div
                    className="text-center p-8 cursor-pointer"
                    onClick={() => alert("Clique aqui e aperte Ctrl+V")}
                  >
                    <ImageIcon
                      size={48}
                      className="mx-auto text-slate-200 mb-4"
                    />
                    <p className="text-slate-400 font-bold text-sm">
                      Cole o print do sistema aqui (Ctrl+V)
                    </p>
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
