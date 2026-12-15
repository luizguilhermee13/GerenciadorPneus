import { lazy, Suspense } from "react";
import { Routes, Route, Link, Navigate } from "react-router-dom";

// Home
import TelaInicial from "../Home/Home";
import HistoricoOperacional from "../Operacional/HistoricoOperacional";
import ConferenciaEscopo from "../Estoque/ConferenciaEscopo";
const Financeiro = lazy(() => import("../Financeiro/Financeiro"));
const Importacoes = lazy(() => import("../Importacoes/Importacoes"));
const RelatoriosReais = lazy(() => import("../Relatorios/RelatoriosReais"));
import AnaliseSucata from "../Sucatas/AnaliseSucata";

// Pneus
import PneusHome from "../Pneus/PneusHome";
import PesquisaPneus from "../Pneus/PesquisaPneus";
import AtualizarCadastro from "../Pneus/AtualizarCadastro";
import PneusARemover from "../Pneus/PneusARemover";
import InventarioPneus from "../Pneus/InventarioPneus";

// Carros
import CarrosInfo from "../Carros/CarrosInfo";

// Calibragem, Equipamentos, Movimentações, Controle KM
import RegistrarFrota from "../Operacional/RegistrarFrota";
import GraficoCalibragem from "../Calibragem/Grafico";
import ImprimirCalibragem from "../Calibragem/Imprimir";
const MovimentosConfirmados = lazy(() => import("../Movimentacoes/MovimentosConfirmados"));
import GraficoMovimentacoes from "../Movimentacoes/Grafico";

// REFORMADORA
import ReformadoraHome from "../Reformadora/ReformadoraHome";
const EnviarColeta = lazy(() => import("../Reformadora/EnviarColeta"));
import AtualizarColeta from "../Reformadora/AtualizarColeta";
import ColetasFeitas from "../Reformadora/ColetasFeitas";
import DadosImportantes from "../Reformadora/DadosImportantes";
import HistoricoPneusRef from "../Reformadora/HistoricoPneusRef";
const IndicadoresRecapagem = lazy(() => import("../Reformadora/IndicadoresRecapagem"));

import { modulos } from "../Operacoes/painel";

const Operacoes = lazy(() => import("../Operacoes/Operacoes"));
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

export default function AppRoutes({ operador }) {
  return (
    <Suspense fallback={<p role="status">Carregando módulo…</p>}>
      <Routes>

        {/* ROTA RAIZ */}
        <Route
          path="/"
          element={<TelaInicial />}
        />

        <Route path="/sulcos" element={<TelaInicial modo="sulcos" />} />
        <Route path="/estoque" element={<TelaInicial modo="estoque" />} />
        <Route path="/importacoes" element={<Importacoes operador={operador} />} />
        <Route path="/relatorios" element={<RelatoriosReais operador={operador} />} />
        <Route path="/financeiro" element={<Financeiro operador={operador} />} />
        <Route path="/estoque/conferencias" element={<ConferenciaEscopo operador={operador} />} />
        <Route path="/estoque/registros" element={<PesquisaPneus modo="estoque" operador={operador} />} />

        {/* MÓDULO PNEUS */}
        <Route path="/pneus">
          <Route path="sucatas" element={<AnaliseSucata operador={operador} />} />
          <Route path="cadastro" element={operador ? <AtualizarCadastro /> : <Navigate to="/pneus/busca" replace />} />
          <Route path="na-reforma" element={<Navigate to="/reformadora/atualizar" replace />} />
          <Route
            index
            element={<PneusHome />}
          />
          <Route
            path="busca"
            element={<PesquisaPneus operador={operador} />}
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
            element={operador ? <AtualizarCadastro /> : <Navigate to="/pneus/busca" replace />}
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
            element={operador ? <EnviarColeta /> : <Navigate to="/reformadora/consultar" replace />}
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

        {/* MÓDULO CARROS E OUTROS */}
        <Route
          path="/carros"
          element={<CarrosInfo />}
        />
        <Route
          path="/controle-km"
          element={operador ? <HistoricoOperacional key="km" modulo="km" operador={operador} /> : <p className="fleet-panel">Registros de quilometragem disponíveis ao operador.</p>}
        />

        <Route path="/controle-km/registrar" element={operador ? <RegistrarFrota key="km" tipo="controle-km" /> : <Navigate to="/controle-km" replace />} />
        {/* MÓDULO CALIBRAGEM */}
        <Route path="/calibragem">
          <Route
            index
            element={<HistoricoOperacional key="calibragem" modulo="calibragem" operador={operador} />}
          />
          <Route
            path="atualizar"
            element={operador ? <RegistrarFrota key="calibragem" tipo="calibragem" /> : <Navigate to="/calibragem" replace />}
          />
          <Route path="registros" element={operador ? <HistoricoOperacional key="calibragem-registros" modulo="calibragemRegistros" operador={operador} /> : <Navigate to="/calibragem" replace />} />
          <Route
            path="grafico"
            element={<GraficoCalibragem />}
          />
          <Route
            path="historico"
            element={<HistoricoOperacional key="calibragem" modulo="calibragem" operador={operador} />}
          />
          <Route
            path="imprimir"
            element={<ImprimirCalibragem />}
          />
        </Route>

        {/* MÓDULO MOVIMENTAÇÕES */}
        <Route path="/movimentacoes">
          <Route
            index
            element={<MovimentosConfirmados operador={operador} /> }
          />
          <Route
            path="atualizar"
            element={<MovimentosConfirmados operador={operador} />}
          />
          <Route
            path="grafico"
            element={<GraficoMovimentacoes />}
          />
          <Route
            path="historico"
            element={<HistoricoOperacional key="movimentacoes" modulo="movimentacoes" />}
          />
        </Route>

        {/* MÓDULO EQUIPAMENTOS */}
        <Route
          path="/equipamentos"
          element={<HistoricoOperacional key="equipamentos" modulo="equipamentos" />}
        />

        {Object.keys(modulos).map(tipo => (
          <Route key={tipo} path={"/demo/" + tipo} element={<Operacoes tipo={tipo} />} />
        ))}
        <Route path="/demo" element={<Navigate to="/demo/movimentacoes" replace />} />
        {/* 404 */}
        <Route path="*" element={<Pagina404 />} />
      </Routes>
    </Suspense>
  );
}
