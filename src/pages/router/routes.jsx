import { Routes, Route, Link, Navigate } from "react-router-dom";

// Home
import TelaInicial from "../Home/Home";

// Pneus
import PneusHome from "../Pneus/PneusHome";
import PesquisaPneus from "../Pneus/PesquisaPneus";
import AtualizarCadastro from "../Pneus/AtualizarCadastro";
import PneusARemover from "../Pneus/PneusARemover";
import InventarioPneus from "../Pneus/InventarioPneus";

// Carros
import CarrosInfo from "../Carros/CarrosInfo";

import Operacoes from "../Operacoes/Operacoes";
import { modulos } from "../Operacoes/painel";

// REFORMADORA
import ReformadoraHome from "../Reformadora/ReformadoraHome";
import EnviarColeta from "../Reformadora/EnviarColeta";
import AtualizarColeta from "../Reformadora/AtualizarColeta";
import ColetasFeitas from "../Reformadora/ColetasFeitas";
import DadosImportantes from "../Reformadora/DadosImportantes";
import HistoricoPneusRef from "../Reformadora/HistoricoPneusRef";
import IndicadoresRecapagem from "../Reformadora/IndicadoresRecapagem";

const Pagina404 = () => (
  <div className="min-h-screen flex flex-col items-center justify-center bg-gray-50 p-8 text-center">
    <h1 className="text-4xl font-bold text-red-600 mb-4">404</h1>
    <h2 className="text-2xl font-semibold text-gray-800 mb-4">
      Página não encontrada
    </h2>
    <Link
      to="/"
      className="px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
    >
      ← Voltar para a página inicial
    </Link>
  </div>
);

export default function AppRoutes() {
  return (
    <Routes>
      {/* ROTA RAIZ */}
      <Route
        path="/"
        element={<TelaInicial />}
      />

      {/* MÓDULO PNEUS */}
      <Route path="/pneus">
        <Route path="cadastro" element={<AtualizarCadastro />} />
        <Route path="na-reforma" element={<Navigate to="/reformadora/consultar" replace />} />
        <Route
          index
          element={<PneusHome />}
        />
        <Route
          path="busca"
          element={<PesquisaPneus />}
        />
        <Route
          path="inventario"
          element={<InventarioPneus />}
        />
        <Route
          path="remover"
          element={<PneusARemover />}
        />
        <Route
          path="editar/:empresa/:fogo"
          element={<AtualizarCadastro />}
        />
      </Route>

      {/* MÓDULO REFORMADORA */}
      <Route path="/reformadora">
        <Route
          index
          element={<ReformadoraHome />}
        />
        <Route
          path="enviar"
          element={<EnviarColeta />}
        />
        <Route
          path="atualizar"
          element={<AtualizarColeta />}
        />
        <Route
          path="consultar"
          element={<ColetasFeitas />}
        />
        <Route
          path="dados-importantes"
          element={<DadosImportantes />}
        />
        <Route
          path="historico"
          element={<HistoricoPneusRef />}
        />
        <Route
          path="indicadores"
          element={<IndicadoresRecapagem />}
        />
      </Route>

      <Route path="/carros" element={<CarrosInfo />} />
      {Object.keys(modulos).map(tipo => (
        <Route key={tipo} path={tipo} element={<Operacoes tipo={tipo} />} />
      ))}
      {Object.keys(modulos).map(tipo => (
        <Route key={tipo} path={"demo/" + tipo} element={<Operacoes tipo={tipo} demo />} />
      ))}
      <Route path="/demo" element={<Navigate to="/demo/movimentacoes" replace />} />
      <Route path="/calibragem/:antiga" element={<Navigate to="/calibragem" replace />} />
      <Route path="/movimentacoes/:antiga" element={<Navigate to="/movimentacoes" replace />} />
      {/* 404 */}
      <Route path="*" element={<Pagina404 />} />
    </Routes>
  );
}
