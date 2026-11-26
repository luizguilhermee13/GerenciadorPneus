import { BrowserRouter, Link, useLocation } from "react-router-dom";
import AppRoutes from "./pages/router/routes"; // ← Adicione "pages/"
import "./App.css";

function Inicio() {
  const { pathname } = useLocation();
  return pathname !== "/" && <nav className="sem-impressao bg-white p-2 text-left"><Link className="text-blue-700 underline" to="/">← Início</Link></nav>;
}

function App() {
  return (
    <BrowserRouter>
      <Inicio />
      <AppRoutes />
    </BrowserRouter>
  );
}

export default App;
