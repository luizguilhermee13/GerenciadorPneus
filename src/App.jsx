import { BrowserRouter, Link, useLocation } from "react-router-dom";
import AppRoutes from "./pages/router/routes"; // ← Adicione "pages/"
import "./App.css";
import AcessoOperador from "./pages/Operacoes/AcessoOperador";

function Inicio() {
  const { pathname } = useLocation();
  return pathname !== "/" && <nav className="sem-impressao bg-white p-2 text-left"><Link className="text-blue-700 underline" to="/">← Início</Link></nav>;
}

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
      <Inicio />
      <Conteudo />
    </BrowserRouter>
  );
}

export default App;
