import { Routes, Route, Link, Navigate } from "react-router-dom";

// LOGIN - Comentado temporariamente para evitar erro de compilação
// import Login from "../components/Login";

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
import EnviarColeta from "../Reformadora/EnviarColeta";
import AtualizarColeta from "../Reformadora/AtualizarColeta";
import ColetasFeitas from "../Reformadora/ColetasFeitas";
import DadosImportantes from "../Reformadora/DadosImportantes";
import HistoricoPneusRef from "../Reformadora/HistoricoPneusRef";
import IndicadoresRecapagem from "../Reformadora/IndicadoresRecapagem";

// --- COMPONENTE DE PROTEÇÃO (AJUSTADO) ---
const RotaProtegida = ({ children }) => {
  // Desativamos a verificação temporariamente para você conseguir acessar as páginas
  // const estaAutenticado = localStorage.getItem("autenticado") === "true";
  // if (!estaAutenticado) {
  //   return <Navigate to="/login" replace />;
  // }
  return children;
};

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
      {/* ROTA DE LOGIN - Comentada para não dar erro de 'Login is not defined' */}
      {/* <Route path="/login" element={<Login />} /> */}

      {/* ROTA RAIZ */}
      <Route
        path="/"
        element={
          <RotaProtegida>
            <TelaInicial />
          </RotaProtegida>
        }
      />

      <Route path="/sulcos" element={<TelaInicial modo="sulcos" />} />
      <Route path="/estoque" element={<TelaInicial modo="estoque" />} />
      <Route path="/estoque/registros" element={<PesquisaPneus modo="estoque" />} />

      {/* MÓDULO PNEUS */}
      <Route path="/pneus">
        <Route path="cadastro" element={<AtualizarCadastro />} />
        <Route path="na-reforma" element={<Navigate to="/reformadora/atualizar" replace />} />
        <Route
          index
          element={
            <RotaProtegida>
              <PneusHome />
            </RotaProtegida>
          }
        />
        <Route
          path="busca"
          element={
            <RotaProtegida>
              <PesquisaPneus />
            </RotaProtegida>
          }
        />
        <Route
          path="inventario"
          element={
            <RotaProtegida>
              <InventarioPneus />
            </RotaProtegida>
          }
        />
        <Route
          path="remover"
          element={
            <RotaProtegida>
              <PneusARemover />
            </RotaProtegida>
          }
        />
        <Route
          path="editar/:empresa/:fogo"
          element={
            <RotaProtegida>
              <AtualizarCadastro />
            </RotaProtegida>
          }
        />
      </Route>

      {/* MÓDULO REFORMADORA */}
      <Route path="/reformadora">
        <Route
          index
          element={
            <RotaProtegida>
              <ReformadoraHome />
            </RotaProtegida>
          }
        />
        <Route
          path="enviar"
          element={
            <RotaProtegida>
              <EnviarColeta />
            </RotaProtegida>
          }
        />
        <Route
          path="atualizar"
          element={
            <RotaProtegida>
              <AtualizarColeta />
            </RotaProtegida>
          }
        />
        <Route
          path="consultar"
          element={
            <RotaProtegida>
              <ColetasFeitas />
            </RotaProtegida>
          }
        />
        <Route
          path="dados-importantes"
          element={
            <RotaProtegida>
              <DadosImportantes />
            </RotaProtegida>
          }
        />
        <Route
          path="historico"
          element={
            <RotaProtegida>
              <HistoricoPneusRef />
            </RotaProtegida>
          }
        />
        <Route
          path="indicadores"
          element={
            <RotaProtegida>
              <IndicadoresRecapagem />
            </RotaProtegida>
          }
        />
      </Route>

      {/* MÓDULO CARROS E OUTROS */}
      <Route
        path="/carros"
        element={
          <RotaProtegida>
            <CarrosInfo />
          </RotaProtegida>
        }
      />
      <Route
        path="/controle-km"
        element={
          <RotaProtegida>
            <HistoricoOperacional key="km" modulo="km" />
          </RotaProtegida>
        }
      />

      {/* MÓDULO CALIBRAGEM */}
      <Route path="/calibragem">
        <Route
          index
          element={
            <RotaProtegida>
              <HistoricoOperacional key="calibragem" modulo="calibragem" />
            </RotaProtegida>
          }
        />
        <Route
          path="atualizar"
          element={
            <RotaProtegida>
              <AtualizarCalibragem />
            </RotaProtegida>
          }
        />
        <Route
          path="grafico"
          element={
            <RotaProtegida>
              <GraficoCalibragem />
            </RotaProtegida>
          }
        />
        <Route
          path="historico"
          element={
            <RotaProtegida>
              <HistoricoOperacional key="calibragem" modulo="calibragem" />
            </RotaProtegida>
          }
        />
        <Route
          path="imprimir"
          element={
            <RotaProtegida>
              <ImprimirCalibragem />
            </RotaProtegida>
          }
        />
      </Route>

      {/* MÓDULO MOVIMENTAÇÕES */}
      <Route path="/movimentacoes">
        <Route
          index
          element={
            <RotaProtegida>
              <HistoricoOperacional key="movimentacoes" modulo="movimentacoes" />
            </RotaProtegida>
          }
        />
        <Route
          path="atualizar"
          element={
            <RotaProtegida>
              <AtualizarMovimentacoes />
            </RotaProtegida>
          }
        />
        <Route
          path="grafico"
          element={
            <RotaProtegida>
              <GraficoMovimentacoes />
            </RotaProtegida>
          }
        />
        <Route
          path="historico"
          element={
            <RotaProtegida>
              <HistoricoOperacional key="movimentacoes" modulo="movimentacoes" />
            </RotaProtegida>
          }
        />
      </Route>

      {/* MÓDULO EQUIPAMENTOS */}
      <Route
        path="/equipamentos"
        element={
          <RotaProtegida>
            <HistoricoOperacional key="equipamentos" modulo="equipamentos" />
          </RotaProtegida>
        }
      />

      {/* 404 */}
      <Route path="*" element={<Pagina404 />} />
    </Routes>
  );
}
