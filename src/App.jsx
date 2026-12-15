import { BrowserRouter, NavLink, useLocation } from "react-router-dom";
import { createElement, lazy, Suspense, useEffect, useRef, useState } from "react";
import { LayoutDashboard, CircleDot, Truck, ArrowLeftRight, Boxes, Wrench, Gauge, Menu, X, Settings, Timer, Receipt, FileUp, Table2 } from "lucide-react";
import Login from "./pages/Auth/Login";
import { erroConfigSupabase, supabase } from "./services/supabaseClient";
import { perfilLegado } from "./services/permissoes";
import "./App.css";

const preview = import.meta.env.VITE_ESTOQUE_PREVIEW;
const rotasPreview = new Set(["/", "/estoque", "/estoque/localizacoes", "/estoque/registros", "/estoque/resumo", "/sulcos", "/sulcos/resumo", "/pneus/busca", "/carros", "/movimentacoes", "/calibragem", "/sucateamento", "/custos", "/importacoes", "/relatorios", "/reformadora", "/reformadora/enviar", "/reformadora/atualizar", "/reformadora/historico"]);

const AppRoutes = lazy(() => import("./pages/router/routes"));
const Etapa6Preview = preview ? lazy(() => import("./pages/Etapa6/Etapa6Preview")) : null;

const secoes = [
  ["Gestão", [
    ["/", "Visão geral", LayoutDashboard],
    ["/pneus", "Pneus", CircleDot],
    ["/carros", "Frota", Truck],
    ["/estoque", "Estoque e inventário", Boxes],
  ]],
  ["Operação", [
    ["/sulcos", "Controle de sulcos", Gauge],
    ["/calibragem", "Calibragem", Gauge],
    ["/movimentacoes", "Movimentações", ArrowLeftRight],
    ["/reformadora", "Reformadora", Wrench],
    ["/sucateamento", "Sucateamento", Boxes],
    ["/controle-km", "Controle KM", Timer],
    ["/equipamentos", "Equipamentos", Settings],
  ]],
  ["Gestão financeira e dados", [["/custos", "Custos", Receipt], ["/importacoes", "Importações", FileUp], ["/relatorios", "Relatórios", Table2]]],
  ["Ambiente de teste", [["/demo", "Demonstração", LayoutDashboard], ...(preview ? [["/etapa-6", "Acessos · Etapa 6", Settings]] : [])]],
];

const menu = secoes.flatMap(([, itens]) => itens);

function Layout({ operador, sair, saindo, erro }) {
  const { pathname } = useLocation();
  const [aberto, setAberto] = useState(false);
  const botaoMenu = useRef(null);
  const sidebar = useRef(null);
  useEffect(() => {
    if (!aberto) return;
    sidebar.current?.querySelector("nav a[aria-current='page'], nav a")?.focus();
    function fechar(event) {
      if (event.key !== "Escape") return;
      setAberto(false);
      botaoMenu.current?.focus();
    }
    window.addEventListener("keydown", fechar);
    return () => window.removeEventListener("keydown", fechar);
  }, [aberto]);
  const atual = menu.find(([url]) => url === "/" ? pathname === "/" : pathname === url || pathname.startsWith(url + "/"));
  return (
    <div className="fleet-shell">
      <a href="#conteudo" className="fleet-skip-link">Ir para o conteúdo</a>
      <aside className={"fleet-sidebar" + (aberto ? " fleet-sidebar-open" : "")} id="fleet-menu" ref={sidebar}>
        <NavLink to="/" className="fleet-brand" onClick={() => setAberto(false)}>
          <span className="fleet-brand-icon"><Truck size={25} /></span>
          <span>Departamento de Pneus<small>Gestão e Qualidade</small></span>
        </NavLink>
        <nav aria-label="Menu principal">
          {secoes.map(([nome, itens]) => <div className="fleet-nav-section" key={nome}>
            <p>{nome}</p>
            {itens.map(([url, label, Icon]) => (
            <NavLink key={url} end={url === "/"} to={url} className={({isActive}) => "fleet-nav" + (isActive ? " fleet-nav-active" : "")} onClick={() => setAberto(false)}>
              {createElement(Icon, { size: 20, "aria-hidden": true })}{label}
            </NavLink>
            ))}
          </div>)}
        </nav>
      </aside>
      {aberto && <button type="button" className="fleet-backdrop" aria-label="Fechar menu" onClick={() => setAberto(false)} />}
      <div className="fleet-body">
        <header className="fleet-header">
          <button type="button" ref={botaoMenu} className="fleet-toggle" aria-label={aberto ? "Fechar menu" : "Abrir menu"} aria-expanded={aberto} aria-controls="fleet-menu" onClick={() => setAberto(v => !v)}>{aberto ? <X /> : <Menu />}</button>
          <div><strong>{atual?.[1] || "Gerenciador de Pneus"}</strong><small>{pathname === "/" ? "Visão geral da frota" : "Gestão operacional"}</small></div>
          <button className="fleet-secondary fleet-signout" disabled={saindo} onClick={sair}>Sair</button>
        </header>
        <main id="conteudo" className="fleet-main">
          {erro && <p role="alert" className="fleet-error">{erro}</p>}
          <Suspense fallback={<p role="status">Carregando módulos…</p>}>
            {preview && <p className="fleet-warning">Preview das Etapas 1 a 6 · Dados fictícios. Alterações são descartadas ao recarregar a página.</p>}
            {preview && pathname === "/etapa-6" ? <Etapa6Preview /> : preview && !rotasPreview.has(pathname) && !/^\/(carros|pneus\/rastreio)\/[^/]+$/.test(pathname)
              ? <p className="fleet-panel">Esta tela está fora deste preview. Use Visão geral ou Estoque e inventário.</p>
              : <AppRoutes operador={operador} />}
          </Suspense>
        </main>
      </div>
    </div>
  );
}
export default function App() {
  const [sessao, setSessao] = useState(undefined);
  const [saindo, setSaindo] = useState(false);
  const [erro, setErro] = useState("");

  useEffect(() => {
    if (!supabase) return;
    const { data: { subscription } } = supabase.auth.onAuthStateChange(
      (_evento, session) => setSessao(session),
    );
    return () => subscription.unsubscribe();
  }, []);

  async function sair() {
    setErro("");
    setSaindo(true);
    try {
      const { error } = await supabase.auth.signOut({ scope: "local" });
      if (error) throw error;
    } catch {
      setErro("Não foi possível encerrar a sessão. Tente novamente.");
    } finally {
      setSaindo(false);
    }
  }

  if (erroConfigSupabase) return <main className="fleet-signin"><p role="alert" className="fleet-error">{erroConfigSupabase}</p></main>;
  if (sessao === undefined) return <p className="fleet-signin" role="status">Verificando sessão…</p>;
  if (!sessao && preview) return <main className="fleet-signin">
    <section className="fleet-panel fleet-signin-form">
      <h1>Preview das Etapas 1 a 6</h1>
      <p className="fleet-muted">Dados fictícios. Escolha um perfil para testar.</p>
      <div className="stock-actions stock-offset">
        <button className="fleet-action" onClick={() => supabase.auth.entrarPreview("operador")}>Entrar como operador</button>
        <button className="fleet-secondary" onClick={() => supabase.auth.entrarPreview("consulta")}>Entrar como consulta</button>
      </div>
    </section>
  </main>;
  if (!sessao) return <Login />;

  const perfil = perfilLegado(sessao);
  const operador = perfil === "operador";
  if (!perfil) {
    return (
      <main className="fleet-signin">
        <div className="fleet-panel fleet-signin-form">
          <h1>Acesso à frota pendente</h1>
          <p>Solicite a liberação do seu perfil ao administrador.</p>
          {erro && <p role="alert" className="fleet-error">{erro}</p>}
          <button className="fleet-secondary" disabled={saindo} onClick={sair}>Sair</button>
        </div>
      </main>
    );
  }

  return <BrowserRouter><Layout operador={operador} sair={sair} saindo={saindo} erro={erro} /></BrowserRouter>;
}
