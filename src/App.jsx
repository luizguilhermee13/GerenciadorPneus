import { BrowserRouter, NavLink, useLocation } from "react-router-dom";
import { createElement, useState } from "react";
import { LayoutDashboard, CircleDot, Truck, ArrowLeftRight, Boxes, Wrench, Gauge, Menu, X, Settings, Timer } from "lucide-react";
import AppRoutes from "./pages/router/routes";
import "./App.css";

const menu = [
  ["/", "Dashboard", LayoutDashboard],
  ["/pneus", "Pneus", CircleDot],
  ["/carros", "Veículos", Truck],
  ["/movimentacoes", "Movimentações", ArrowLeftRight],
  ["/estoque", "Estoque", Boxes],
  ["/reformadora", "Recapadora", Wrench],
  ["/sulcos", "Sulcos", Gauge],
  ["/calibragem", "Calibragem", Gauge],
  ["/controle-km", "Controle KM", Timer],
  ["/equipamentos", "Equipamentos", Settings],
];

function Layout() {
  const { pathname } = useLocation();
  const [aberto, setAberto] = useState(false);
  const atual = menu.find(([url]) => url === "/" ? pathname === "/" : pathname === url || pathname.startsWith(url + "/"));
  return (
    <div className="fleet-shell">
      <aside className={"fleet-sidebar" + (aberto ? " fleet-sidebar-open" : "")} id="fleet-menu">
        <NavLink to="/" className="fleet-brand" onClick={() => setAberto(false)}>
          <span className="fleet-brand-icon"><Truck size={25} /></span>
          <span>Departamento de Pneus<small>Gestão e Qualidade</small></span>
        </NavLink>
        <nav aria-label="Menu principal">
          {menu.map(([url, label, Icon]) => (
            <NavLink key={url} end={url === "/"} to={url} className={({isActive}) => "fleet-nav" + (isActive ? " fleet-nav-active" : "")} onClick={() => setAberto(false)}>
              {createElement(Icon, { size: 20, "aria-hidden": true })}{label}
            </NavLink>
          ))}
        </nav>
      </aside>
      {aberto && <button type="button" className="fleet-backdrop" aria-label="Fechar menu" onClick={() => setAberto(false)} />}
      <div className="fleet-body">
        <header className="fleet-header">
          <button type="button" className="fleet-toggle" aria-label={aberto ? "Fechar menu" : "Abrir menu"} aria-expanded={aberto} aria-controls="fleet-menu" onClick={() => setAberto(v => !v)}>{aberto ? <X /> : <Menu />}</button>
          <div><strong>{atual?.[1] || "Gerenciador de Pneus"}</strong><small>{pathname === "/" ? "Visão geral da frota" : "Gestão operacional"}</small></div>
        </header>
        <main className="fleet-main"><AppRoutes /></main>
      </div>
    </div>
  );
}
export default function App() {
  return <BrowserRouter><Layout /></BrowserRouter>;
}
