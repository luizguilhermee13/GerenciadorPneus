import { Link } from "react-router-dom";

function TelaInicial() {
  const topicos = [
    {
      img: "assets/pneusPage.png",
      label: "Pneus",
      path: "/pneus",
      color: "bg-blue-50",
    },
    {
      img: "assets/reformaddoraPage.png",
      label: "Recapagem",
      path: "/reformadora",
      color: "bg-orange-50",
    },
    {
      img: "assets/movimentacoesPage.png",
      label: "Movimentações",
      path: "/movimentacoes",
      color: "bg-orange-50",
    },
    {
      img: "assets/calibragemPage.png",
      label: "Calibragem",
      path: "/calibragem",
      color: "bg-blue-50",
    },
    {
      img: "assets/carrosPage.png",
      label: "Carros",
      path: "/carros",
      color: "bg-green-50",
    },
    {
      img: "assets/fechadoPage.png",
      label: "Controle KM",
      path: "/controle-km",
      color: "bg-blue-50",
    },
    {
      img: "assets/equipamentosPage.png",
      label: "Equipamentos",
      path: "/equipamentos",
      color: "bg-blue-50",
    },
    { img: "assets/imgsCards.png", label: "Demonstração", path: "/demo", color: "bg-green-50" },
  ];
  return (
    <main className="min-h-screen bg-white p-5 md:p-10">
      <h1 className="mb-6 text-2xl font-bold text-slate-800">Gerenciador de Pneus</h1>
      <div className="mx-auto grid max-w-6xl grid-cols-2 gap-4 md:grid-cols-4">
        {topicos.map(({ path, img, label, color }) => (
          <Link key={path} to={path} className={color + " rounded-2xl p-3 text-center shadow-sm hover:shadow-lg"}>
            <img src={"/" + img} alt="" className="mx-auto aspect-square w-full object-contain" />
            <span className="font-bold">{label}</span>
          </Link>
        ))}
      </div>
    </main>
  );
}

export default TelaInicial;
