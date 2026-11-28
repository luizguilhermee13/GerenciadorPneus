import { useEffect, useRef } from "react";
import { Link } from "react-router-dom";
import { abrirPainel, demonstracao, modulos } from "./painel";
import "./painel.css";

function Painel({ tipo }) {
  const root = useRef(null);
  useEffect(() => abrirPainel(root.current, tipo, demonstracao), [tipo]);
  return <div ref={root} />;
}

export default function Operacoes({ tipo }) {
  return <section className="operacoes">
    <nav>{Object.entries(modulos).map(([rota, modulo]) =>
      <Link key={rota} aria-current={tipo === rota ? "page" : undefined} to={"/demo/" + rota}>{modulo.titulo}</Link>
    )}</nav>
    <p>Demonstração local • Empresa 27 • Fogo 00123 • Carro 1001. Os dados ficam neste navegador.</p>
    <Painel key={tipo} tipo={tipo} />
  </section>;
}
