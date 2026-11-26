import { BrowserRouter, useLocation } from "react-router-dom";
import AppRoutes from "./pages/router/routes"; // ← Adicione "pages/"
import "./App.css";
import AcessoOperador from "./pages/Operacoes/AcessoOperador";

import PainelFrota from "./layout/PainelFrota";

function Conteudo() {
  const { pathname } = useLocation();
  const protegido = /^\/(movimentacoes|calibragem|controle-km|equipamentos)(\/|$)/.test(pathname)
    || /^\/pneus\/(inventario|remover|editar|cadastro)(\/|$)/.test(pathname)
    || /^\/reformadora\/(enviar|atualizar|consultar)(\/|$)/.test(pathname);
  return protegido ? <AcessoOperador><AppRoutes /></AcessoOperador> : <AppRoutes />;
}

function App() {
  return (
    <BrowserRouter>
      <PainelFrota><Conteudo /></PainelFrota>
    </BrowserRouter>
  );
}

export default App;
