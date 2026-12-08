import { lazy, Suspense } from "react";
import { Routes, Route, Link, Navigate } from "react-router-dom";

// Home
import TelaInicial from "../Home/Home";
import HistoricoOperacional from "../Operacional/HistoricoOperacional";

// Pneus
import PneusHome from "../Pneus/PneusHome";
import PesquisaPneus from "../Pneus/PesquisaPneus";
import AtualizarCadastro from "../Pneus/AtualizarCadastro";
import PneusARemover from "../Pneus/PneusARemover";
import InventarioPneus from "../Pneus/InventarioPneus";

// Carros
import CarrosInfo from "../Carros/CarrosInfo";

// Calibragem, Equipamentos, Movimentações, Controle KM
import AtualizarCalibragem from "../Calibragem/Atualizar";
import GraficoCalibragem from "../Calibragem/Grafico";
import ImprimirCalibragem from "../Calibragem/Imprimir";
import AtualizarMovimentacoes from "../Movimentacoes/Atualizar";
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

const DetalheOperacional = lazy(() => import("../Operacao/OperacaoPneus").then(m => ({ default: m.DetalheOperacional })));
const HistoricoPneus = lazy(() => import("../Operacao/OperacaoPneus").then(m => ({ default: m.HistoricoPneus })));
const Financeiro = lazy(() => import("../Financeiro/Financeiro"));
const Importacoes = lazy(() => import("../Importacoes/Importacoes"));
const Relatorios = lazy(() => import("../Relatorios/Relatorios"));
const Sucatas = lazy(() => import("../Sucatas/Sucatas"));
const Conferencias = lazy(() => import("../Estoque/Conferencias"));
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

        <Route path="/sulcos" element={<HistoricoPneus key="sulco" tipo="sulco" />} />
        <Route path="/sulcos/resumo" element={<TelaInicial modo="sulcos" />} />
        <Route path="/carros/:carro" element={<DetalheOperacional key="carro" operador={operador} />} />
        <Route path="/pneus/rastreio/:uid" element={<DetalheOperacional key="pneu" operador={operador} />} />
        <Route path="/custos" element={<Financeiro operador={operador} />} />
        <Route path="/importacoes" element={<Importacoes operador={operador} />} />
        <Route path="/relatorios" element={<Relatorios />} />
        <Route path="/sucateamento" element={<Sucatas operador={operador} />} />
        <Route path="/estoque" element={<Conferencias operador={operador} />} />
        <Route path="/estoque/resumo" element={<TelaInicial modo="estoque" />} />
        <Route path="/estoque/localizacoes" element={<PesquisaPneus modo="localizacao" operador={operador} />} />
        <Route path="/estoque/registros" element={<PesquisaPneus modo="estoque" operador={operador} />} />

        {/* MÓDULO PNEUS */}
        <Route path="/pneus">
          <Route path="cadastro" element={operador ? <AtualizarCadastro /> : <Navigate to="/pneus/busca" replace />} />
          <Route path="na-reforma" element={<Navigate to="/reformadora/atualizar" replace />} />
          <Route
            index
            element={<PneusHome operador={operador} />}
          />
          <Route
            path="busca"
            element={<PesquisaPneus operador={operador} />}
          />
          <Route
            path="inventario"
            element={<InventarioPneus operador={operador} />}
          />
          <Route
            path="remover"
            element={<PneusARemover operador={operador} />}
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
            element={<ReformadoraHome operador={operador} />}
          />
          <Route
            path="enviar"
            element={operador ? <EnviarColeta /> : <Navigate to="/reformadora/consultar" replace />}
          />
          <Route
            path="atualizar"
            element={<AtualizarColeta operador={operador} />}
          />
          <Route
            path="consultar"
            element={<ColetasFeitas operador={operador} />}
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
          element={<HistoricoOperacional key="km" modulo="km" />}
        />

        {/* MÓDULO CALIBRAGEM */}
        <Route path="/calibragem">
          <Route
            index
            element={<HistoricoPneus key="calibragem" tipo="calibragem" />}
          />
          <Route
            path="atualizar"
            element={<AtualizarCalibragem />}
          />
          <Route
            path="grafico"
            element={<GraficoCalibragem />}
          />
          <Route
            path="historico"
            element={<HistoricoOperacional key="calibragem" modulo="calibragem" />}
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
            element={<HistoricoPneus key="movimentacoes" tipo="movimentacoes" />}
          />
          <Route
            path="atualizar"
            element={<AtualizarMovimentacoes />}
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
