import React, { useState, useRef } from "react";
import { useNavigate } from "react-router-dom";
import {
  Save,
  Camera,
  Trash2,
  ArrowLeft,
  Loader2,
  PlusCircle,
} from "lucide-react";
import { supabase } from "../../services/supabaseClient";

// ==========================================
// CONFIGURAÇÕES E OPÇÕES
// ==========================================
const OPCOES_PNEUS = {
  GOODYEAR: [
    "KMAX EXTREME",
    "ARMOR MAX MSS",
    "ARMOR MAX MSA",
    "URBAN MAX",
    "REGIONAL RHS",
  ],
  MICHELIN: ["IN CITY", "XWORKS", "XIU3"],
  PIRELLI: ["MC01"],
  DUNLOP: ["SP176"],
  DURABLE: ["DR766"],
  BRIDGESTONE: ["R163"],
};

const MEDIDAS_LISTA = [
  "275/80R22.5",
  "215/75R17.5",
  "295/80R22.5",
  "235/75R17.5",
];

const EMPRESAS_LISTA = import.meta.env.VITE_ESTOQUE_PREVIEW ? ["DEMO"] : ["27", "28", "77", "027"];

const GARAGENS = [
  { id: 1, nome: "SÃO FRANCISCO" },
  { id: 2, nome: "VITORINO" },
  { id: 3, nome: "BANDEIRANTES" },
];

function EnviarColeta() {
  const navigate = useNavigate();
  const fileInputRef = useRef(null);
  const envioRef = useRef(null);
  const [pneus, setPneus] = useState([]);
  const [loading, setLoading] = useState(false);
  const [ocrLoading, setOcrLoading] = useState(false);

  const [cabecalho, setCabecalho] = useState({
    numeroNota: "",
    dataColeta: new Date().toISOString().split("T")[0],
    id_garagem: 1,
    id_reformadora: 1,
  });

  const getOpcoesPreco = (medida) => {
    if (medida.includes("275")) return [525, 630];
    if (medida.includes("215")) return [365];
    return [525];
  };

  const adicionarLinhaManual = () => {
    const medidaPadrao = "275/80R22.5";
    setPneus([
      ...pneus,
      {
        posicao: pneus.length + 1,
        empresa: "",
        medida: medidaPadrao,
        marca: "GOODYEAR",
        desenho: "KMAX EXTREME",
        fogo: "",
        dot: "",
        vida: 1,
        motivo: "REFORMA",
        preco: getOpcoesPreco(medidaPadrao)[0],
      },
    ]);
  };

  const processarDadosOCR = async (fogoList) => {
    const novosPneus = [];

    for (const item of fogoList) {
      if (item.length === 4 && novosPneus.length > 0) {
        novosPneus[novosPneus.length - 1].dot = item;
        continue;
      }

      const { data: encontrados, error } = await supabase
        .from("pneus")
        .select('"Emp",medida,marca,desenho,dot,vida')
        .eq("Nr Pneu", item)
        .limit(2);
      if (error) throw error;

      if (encontrados.length > 1) {
        throw new Error("O número de fogo aparece em mais de uma empresa. Inclua o pneu manualmente.");
      }
      const [pneuDb] = encontrados;
      const medida = pneuDb?.medida || "275/80R22.5";

      novosPneus.push({
        posicao: pneus.length + novosPneus.length + 1,
        empresa: pneuDb?.["Emp"] || "",
        medida: medida,
        marca: pneuDb?.marca || "GOODYEAR",
        desenho: pneuDb?.desenho || "KMAX EXTREME",
        fogo: item,
        dot: pneuDb?.dot || "",
        vida: pneuDb?.vida || 1,
        motivo: "REFORMA",
        preco: getOpcoesPreco(medida)[0],
      });
    }
    setPneus((prev) => [...prev, ...novosPneus]);
  };

  const handleCameraChange = async (event) => {
    if (import.meta.env.VITE_ESTOQUE_PREVIEW) return;
    const file = event.target.files[0];
    if (!file) return;

    const formData = new FormData();
    formData.append("file", file);

    setOcrLoading(true);

    try {
      const response = await fetch(
        "https://sistema-ocr-backend.onrender.com/scan-pneu",
        {
          method: "POST",
          body: formData,
        },
      );

      if (!response.ok) {
        throw new Error("Erro na resposta do servidor OCR.");
      }

      const data = await response.json();

      if (data.status === "sucesso") {
        try {
          await processarDadosOCR(data.fogo_list);
        } catch (error) {
          console.error("Erro ao consultar pneus identificados:", error);
          alert(error instanceof Error ? error.message : "Não foi possível consultar os pneus identificados no Supabase.");
        }
      } else {
        alert("OCR não identificou números de fogo.");
      }
    } catch (err) {
      console.error("Erro OCR:", err);
      alert(
        "Erro ao conectar com o servidor no Render. Verifique se ele está ativo.",
      );
    } finally {
      setOcrLoading(false);
      if (fileInputRef.current) fileInputRef.current.value = "";
    }
  };

  const atualizarPneu = (index, campo, valor) => {
    const novaLista = [...pneus];
    if (campo === "vida") {
      const v = parseInt(valor);
      novaLista[index][campo] = v > 9 ? 9 : v < 0 ? 0 : v;
    } else {
      novaLista[index][campo] = valor;
    }
    if (campo === "marca") novaLista[index].desenho = OPCOES_PNEUS[valor][0];
    if (campo === "medida") novaLista[index].preco = getOpcoesPreco(valor)[0];
    setPneus(novaLista);
  };

  const salvarColeta = async () => {
    if (!cabecalho.numeroNota || pneus.length === 0)
      return alert("Verifique a nota e os pneus.");

    if (pneus.some(({ empresa, fogo }) => !empresa.trim() || !fogo.trim()))
      return alert("Informe empresa e número de fogo em todos os pneus.");

    setLoading(true);
    try {
      const coleta = {
        nota: cabecalho.numeroNota,
        envio: cabecalho.dataColeta,
        garagem: Number(cabecalho.id_garagem),
        reformadora: Number(cabecalho.id_reformadora),
        linhas: pneus.map(({ empresa, fogo, medida, marca, desenho, dot, vida, preco, motivo }) =>
          ({ empresa, fogo, medida, marca, desenho, dot, vida: String(vida), preco, motivo }),
        ),
      };
      const assinatura = JSON.stringify(coleta);
      if (envioRef.current?.assinatura !== assinatura) {
        envioRef.current = { assinatura, pedido: crypto.randomUUID() };
      }
      const { error } = await supabase.rpc("registrar_coleta_frota_v2", {
        pedido: envioRef.current.pedido,
        ...coleta,
      });
      if (error) throw error;
      envioRef.current = null;

      alert("Coleta salva com sucesso!");
      navigate("/reformadora");
    } catch (e) {
      alert("Erro ao salvar: " + e.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen bg-slate-50 p-4">
      <div className="max-w-full mx-auto">
        <div className="flex justify-between items-center mb-6">
          <button
            onClick={() => navigate(-1)}
            className="text-slate-500 font-bold text-xs flex items-center gap-2"
          >
            <ArrowLeft size={16} /> VOLTAR
          </button>
          <div className="flex gap-2">
            <input
              type="file"
              ref={fileInputRef}
              onChange={handleCameraChange}
              className="hidden"
              accept="image/*"
              capture="environment"
            />
            <button
              onClick={() => fileInputRef.current.click()}
              disabled={ocrLoading || import.meta.env.VITE_ESTOQUE_PREVIEW}
              className="bg-emerald-600 disabled:bg-emerald-400 text-white px-4 py-2 rounded-lg font-bold flex items-center gap-2"
            >
              {ocrLoading ? (
                <Loader2 className="animate-spin" size={18} />
              ) : (
                <Camera size={18} />
              )}{" "}
              ESCANEAR
            </button>
            <button
              onClick={salvarColeta}
              disabled={loading}
              className="bg-blue-600 disabled:bg-blue-400 text-white px-4 py-2 rounded-lg font-bold flex items-center gap-2"
            >
              {loading ? (
                <Loader2 className="animate-spin" size={18} />
              ) : (
                <Save size={18} />
              )}{" "}
              FINALIZAR
            </button>
          </div>
        </div>

        {/* Cabeçalho */}
        <div className="bg-white p-6 rounded-xl shadow-sm border mb-4 grid grid-cols-1 md:grid-cols-3 gap-6">
          <div className="flex flex-col">
            <label className="text-[10px] font-bold text-slate-400 uppercase mb-1">
              Nº Nota / Coleta
            </label>
            <input
              type="text"
              value={cabecalho.numeroNota}
              onChange={(e) =>
                setCabecalho({
                  ...cabecalho,
                  numeroNota: e.target.value.toUpperCase(),
                })
              }
              className="font-bold outline-none text-blue-600 border-b focus:border-blue-400 pb-1"
              placeholder="DIGITE O NÚMERO"
            />
          </div>
          <div className="flex flex-col">
            <label className="text-[10px] font-bold text-slate-400 uppercase mb-1">
              Data Coleta
            </label>
            <input
              type="date"
              value={cabecalho.dataColeta}
              onChange={(e) =>
                setCabecalho({ ...cabecalho, dataColeta: e.target.value })
              }
              className="font-bold outline-none border-b focus:border-blue-400 pb-1"
            />
          </div>
          <div className="flex flex-col">
            <label className="text-[10px] font-bold text-slate-400 uppercase mb-1">
              Garagem Origem
            </label>
            <select
              value={cabecalho.id_garagem}
              onChange={(e) =>
                setCabecalho({ ...cabecalho, id_garagem: e.target.value })
              }
              className="font-bold outline-none border-b focus:border-blue-400 pb-1 bg-transparent"
            >
              {GARAGENS.map((g) => (
                <option key={g.id} value={g.id}>
                  {g.nome}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Tabela */}
        <div className="bg-white rounded-xl shadow-sm border overflow-x-auto">
          <table className="w-full text-left">
            <thead className="bg-slate-100 text-[9px] font-bold text-slate-500 uppercase border-b">
              <tr>
                <th className="p-3">Empresa</th>
                <th className="p-3">Medida</th>
                <th className="p-3">Marca</th>
                <th className="p-3">Desenho</th>
                <th className="p-3">Nº Fogo</th>
                <th className="p-3">Dot</th>
                <th className="p-3">Vida</th>
                <th className="p-3">Serviço</th>
                <th className="p-3 text-right">Preço</th>
                <th className="p-3"></th>
              </tr>
            </thead>
            <tbody className="divide-y text-xs">
              {pneus.map((p, i) => (
                <tr key={i} className="hover:bg-slate-50">
                  <td className="p-2">
                    <select
                      value={p.empresa}
                      onChange={(e) =>
                        atualizarPneu(i, "empresa", e.target.value)
                      }
                      className="p-1 border rounded w-20 outline-none"
                    >
                      <option value="">Selecione</option>
                      {p.empresa && !EMPRESAS_LISTA.includes(p.empresa) && (
                        <option value={p.empresa}>{p.empresa}</option>
                      )}
                      {EMPRESAS_LISTA.map((e) => (
                        <option key={e} value={e}>
                          {e}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="p-2">
                    <select
                      value={p.medida}
                      onChange={(e) =>
                        atualizarPneu(i, "medida", e.target.value)
                      }
                      className="p-1 border rounded w-32 outline-none"
                    >
                      {MEDIDAS_LISTA.map((m) => (
                        <option key={m} value={m}>
                          {m}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="p-2">
                    <select
                      value={p.marca}
                      onChange={(e) =>
                        atualizarPneu(i, "marca", e.target.value)
                      }
                      className="p-1 border rounded w-28 font-semibold outline-none"
                    >
                      {Object.keys(OPCOES_PNEUS).map((m) => (
                        <option key={m} value={m}>
                          {m}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="p-2">
                    <select
                      value={p.desenho}
                      onChange={(e) =>
                        atualizarPneu(i, "desenho", e.target.value)
                      }
                      className="p-1 border rounded w-36 outline-none"
                    >
                      {OPCOES_PNEUS[p.marca]?.map((d) => (
                        <option key={d} value={d}>
                          {d}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="p-2">
                    <input
                      type="text"
                      value={p.fogo}
                      onChange={(e) => atualizarPneu(i, "fogo", e.target.value)}
                      className="bg-blue-50 text-blue-700 font-bold p-1 rounded w-24 text-center outline-none ring-1 ring-blue-100"
                    />
                  </td>
                  <td className="p-2">
                    <input
                      type="text"
                      value={p.dot}
                      onChange={(e) => atualizarPneu(i, "dot", e.target.value)}
                      className="p-1 border rounded w-16 text-center outline-none"
                      maxLength={4}
                    />
                  </td>
                  <td className="p-2">
                    <input
                      type="number"
                      value={p.vida}
                      min="0"
                      max="9"
                      onChange={(e) => atualizarPneu(i, "vida", e.target.value)}
                      className="p-1 border rounded w-12 text-center outline-none"
                    />
                  </td>
                  <td className="p-2">
                    <select
                      value={p.motivo}
                      onChange={(e) =>
                        atualizarPneu(i, "motivo", e.target.value)
                      }
                      className="p-1 border rounded w-28 bg-slate-50 font-bold outline-none"
                    >
                      <option value="REFORMA">REFORMA</option>
                      <option value="CONSERTO">CONSERTO</option>
                    </select>
                  </td>
                  <td className="p-2 text-right">
                    <select
                      value={p.preco}
                      onChange={(e) =>
                        atualizarPneu(i, "preco", parseFloat(e.target.value))
                      }
                      className="p-1 border rounded w-24 text-right font-bold text-emerald-600 outline-none"
                    >
                      {getOpcoesPreco(p.medida).map((pr) => (
                        <option key={pr} value={pr}>
                          {pr.toLocaleString("pt-BR", {
                            style: "currency",
                            currency: "BRL",
                          })}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="p-2">
                    <button
                      onClick={() =>
                        setPneus(pneus.filter((_, idx) => idx !== i))
                      }
                      className="text-slate-300 hover:text-red-500"
                    >
                      <Trash2 size={16} />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>

          <button
            onClick={adicionarLinhaManual}
            className="w-full p-4 bg-slate-50 text-slate-500 font-bold text-[10px] flex items-center justify-center gap-2 hover:bg-slate-100 border-t"
          >
            <PlusCircle size={14} /> ADICIONAR PNEU MANUALMENTE
          </button>
        </div>
      </div>
    </div>
  );
}

export default EnviarColeta;
