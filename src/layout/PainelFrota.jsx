import { useEffect, useRef } from "react";
import { Link, NavLink, useLocation } from "react-router-dom";
import { LayoutDashboard, Disc3, BusFront, ArrowLeftRight, Wrench, Gauge, Route, Briefcase, MonitorPlay, Menu, X } from "lucide-react";

const modulos = [
  ["/","Dashboard",LayoutDashboard], ["/pneus","Pneus",Disc3], ["/carros","Veículos",BusFront],
  ["/movimentacoes","Movimentações",ArrowLeftRight], ["/reformadora","Recapadora",Wrench],
  ["/calibragem","Calibragem",Gauge], ["/controle-km","Controle de KM",Route],
  ["/equipamentos","Equipamentos",Briefcase], ["/demo","Demonstração",MonitorPlay]
];
const abas = {
  pneus: [["","Resumo"],["busca","Catálogo de pneus"],["cadastro","Cadastro individual"],["inventario","Inventário"],["remover","Análise de estoque"]],
  reformadora: [["","Resumo"],["enviar","Enviar coleta"],["atualizar","Atualizar coleta"],["consultar","Coletas"],["historico","Histórico"],["indicadores","Indicadores"],["dados-importantes","Dados importantes"]]
};
function Navegacao({ fechar }) {
  return <nav className="frota-links" aria-label="Módulos da frota">{modulos.map(([url,label,Icon]) =>
    <NavLink key={url} end={url === "/"} to={url} onClick={fechar}><Icon size={19} aria-hidden="true"/>{label}</NavLink>
  )}</nav>;
}
function Marca() {
  return <Link to="/" className="frota-marca"><span><Disc3 size={26}/></span><div>Departamento de Pneus<small>Gestão e Qualidade</small></div></Link>;
}
export default function PainelFrota({ children }) {
  const { pathname } = useLocation();
  const grupo = pathname.split("/")[1];
  const item = modulos.find(([url]) => url === (grupo ? "/" + grupo : "/"));
  const Icon = item?.[2] || Disc3;
  const dialog = useRef(null);
  const botao = useRef(null);
  useEffect(() => {
    dialog.current?.close();
    window.scrollTo(0,0);
  }, [pathname]);
  return <div className="frota-layout">
    <aside className="frota-lateral"><Marca/><Navegacao/></aside>
    <dialog ref={dialog} className="frota-drawer" aria-label="Menu de navegação"
      onClose={() => botao.current?.focus()} onClick={e => {if(e.target === e.currentTarget) dialog.current.close();}}>
      <div><button className="frota-fechar" onClick={() => dialog.current.close()} aria-label="Fechar menu"><X/></button>
      <Marca/><Navegacao fechar={() => dialog.current.close()}/></div>
    </dialog>
    <div className="frota-coluna">
      <header className="frota-header"><button ref={botao} className="frota-menu" aria-label="Abrir menu" onClick={() => dialog.current.showModal()}><Menu/></button>
        <span className="frota-icone"><Icon size={23}/></span>
        <div><strong>{item?.[1] || "Gerenciador de Pneus"}</strong><small>{grupo ? "Departamento de Pneus" : "Visão geral da frota"}</small></div>
      </header>
      {abas[grupo] && <nav className="frota-abas" aria-label="Páginas do módulo">{abas[grupo].map(([rota,label]) =>
        <NavLink end key={rota} to={"/"+grupo+(rota?"/"+rota:"")}>{label}</NavLink>)}</nav>}
      <div className="frota-conteudo">{children}</div>
    </div>
  </div>;
}
