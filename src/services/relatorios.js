import { todas } from "./dadosFrota";

const pneus = 'uid,"Emp","Nr Pneu",vida,garagem,posicao,localizacao,sulco_atual,marca,medida,status_pneu';
const chavesFinanceiras = ["nota","serie","data","empresa","garagem","fornecedor"];
const eventos = ["data","empresa","fogo","garagem","veiculo","posicao","tipo","detalhe","responsavel"];

export const relatorios = {
  estoque:{nome:"Conferências de estoque",campos:["data","garagem","localizacao","medida","categoria","sistema","fisico","diferenca","justificativa","observacao"],data:true},
  auditoria:{nome:"Auditorias de inventário por veículo",campos:["data","veiculo","garagem","posicao","situacao","descricao"],data:true},
  divergencias:{nome:"Divergências de estoque",campos:["data","garagem","localizacao","medida","categoria","sistema","fisico","diferenca","justificativa","observacao"],data:true},
  localizacao:{nome:"Pneus por localização",campos:["empresa","fogo","garagem","localizacao","posicao","situacao","marca","medida"]},
  vida:{nome:"Pneus por vida",campos:["empresa","fogo","garagem","vida","marca","medida","situacao"]},
  sulco:{nome:"Pneus por sulco",campos:["empresa","fogo","garagem","sulco","posicao","vida","marca","medida"]},
  calibragem:{nome:"Calibragem da frota",campos:eventos,data:true},
  movimentos:{nome:"Movimentações",campos:eventos,data:true},
  recapagens:{nome:"Recapagens e consertos",campos:["data","empresa","fogo","nota","garagem","reformadora","servico","situacao","retorno","valor"],data:true},
  sucateamento:{nome:"Sucateamento",campos:["data","empresa","fogo","garagem","situacao","motivo","regiao","vida","marca","medida","km"],data:true},
  motivos:{nome:"Motivos de sucateamento",campos:["codigo","descricao","regiao","motivo_sistema"]},
  custos:{nome:"Custos com pneus",campos:[...chavesFinanceiras,"categoria","descricao","quantidade","unitario","valor"],data:true},
  parcelas:{nome:"Notas fiscais e parcelas",campos:[...chavesFinanceiras,"parcela","vencimento","pago_em","situacao","valor"],data:true},
  individual:{nome:"Histórico individual do pneu",campos:[...eventos,"valor"],data:true,identificar:true},
};
const numerico = v => v == null || v === "" ? null : Number(v);
const indexar = (dados,chave="id") => new Map(dados.map(x=>[x[chave],x]));
function dataLocal(v) {
  return v.includes("T") ? new Intl.DateTimeFormat("sv-SE",{dateStyle:"short",timeZone:"America/Sao_Paulo"}).format(new Date(v)) : v;
}
function pneu(p) {
  return {empresa:p.Emp,fogo:p["Nr Pneu"],garagem:p.garagem,localizacao:p.localizacao,posicao:p.posicao,
    vida:p.vida,sulco:numerico(p.sulco_atual),marca:p.marca,medida:p.medida,situacao:p.status_pneu};
}
function detalheEvento(e) {
  const d=e.dados;
  if(e.tipo==="calibragem")return d.antes+" → "+d.depois+" PSI";
  if(e.tipo==="sulco")return d.mm+" mm";
  if(e.tipo==="retirada")return [d.destino,d.garagem].filter(Boolean).join(" · ");
  if(e.tipo==="instalacao")return [d.posicao_anterior,d.localizacao_anterior].filter(Boolean).join(" · ");
  return d.core?"CORE":"Não CORE";
}
async function operacional(tipo,uid) {
  const [linhas,carros] = await Promise.all([
    todas("pneu_eventos","*",q=>uid?q.eq("pneu_uid",uid):tipo==="calibragem"?q.eq("tipo","calibragem"):q.in("tipo",["instalacao","retirada"])),
    todas("carros","id,numero_carro"),
  ]);
  const index = indexar(carros);
  return linhas.map(e=>({data:e.ocorrido_em,empresa:e.empresa,fogo:e.fogo,garagem:e.dados.garagem_origem,
    veiculo:index.get(e.carro_id)?.numero_carro,posicao:e.posicao,tipo:e.tipo,detalhe:detalheEvento(e),responsavel:e.responsavel}));
}
async function reformadora(uid) {
  const [itens,coletas,reformadoras,garagens] = await Promise.all([
    todas("itens_coleta","*",q=>uid?q.eq("pneu_uid",uid):q),
    todas("coletas","id,numero_nota,data_envio,id_reformadora,id_garagem"),
    todas("empresas_reformadoras","id,nome"),todas("garagens","id,nome"),
  ]);
  const co=indexar(coletas), re=indexar(reformadoras), ga=indexar(garagens);
  return itens.map(i=>{
    const c=co.get(i.id_coleta) ?? i.coletas;
    return {id:i.id,data:c?.data_envio,empresa:i.empresa_pneu,fogo:i.numero_fogo,nota:c?.numero_nota,
      garagem:ga.get(c?.id_garagem)?.nome,reformadora:re.get(c?.id_reformadora)?.nome,servico:i.motivo_saida,
      situacao:i.status_item,retorno:i.data_entrega,valor:numerico(i.valor_reforma)};
  });
}
async function financeiro(tipo,uid) {
  const [notas,fornecedores,detalhes,categorias,coleta] = await Promise.all([
    todas("fin_notas"),todas("fin_fornecedores","id,nome"),
    todas(tipo==="parcelas"?"fin_parcelas":"fin_itens"),todas("fin_categorias","id,nome"),
    uid?todas("itens_coleta","id,pneu_uid",q=>q.eq("pneu_uid",uid)):[],
  ]);
  const n=indexar(notas), f=indexar(fornecedores), c=indexar(categorias), vinculos=indexar(coleta);
  return detalhes.filter(i=>!uid||vinculos.has(i.coleta_item_id)).map(i=>{
    const nota=n.get(i.nota_id);
    if(!nota)return null;
    return {nota:nota.numero,serie:nota.serie,data:nota.emissao,empresa:nota.empresa,garagem:nota.garagem,fornecedor:f.get(nota.fornecedor_id)?.nome,
      ...(tipo==="parcelas"?{parcela:i.ordem,vencimento:i.vencimento,pago_em:i.pago_em,situacao:i.pago_em?"Pago":"A pagar",valor:numerico(i.valor)}:
        {categoria:c.get(i.categoria_id)?.nome,descricao:i.descricao,quantidade:numerico(i.quantidade),unitario:numerico(i.unitario),valor:numerico(i.total)})};
  }).filter(Boolean);
}
async function sucatas(uid) {
  return (await todas("pneu_sucatas","*",q=>uid?q.eq("pneu_uid",uid):q)).map(s=>({data:s.baixado_em||s.criado_em,empresa:s.empresa,fogo:s.fogo,
    garagem:s.dados.garagem,situacao:s.estado,motivo:s.dados.motivo,regiao:s.dados.regiao,vida:s.dados.vida,marca:s.dados.marca,
    medida:s.dados.medida,km:numerico(s.dados.km)}));
}

export async function coletar(tipo,filtros) {
  let linhas;
  if (["estoque","divergencias"].includes(tipo)) {
    linhas=(await todas("estoque_conferencias")).flatMap(c=>c.linhas.map(l=>({data:c.criado_em,garagem:c.garagem,
      localizacao:c.localizacao,medida:c.medida,...l,diferenca:l.fisico-l.sistema,observacao:c.observacao})));
    if(tipo==="divergencias") linhas=linhas.filter(l=>l.diferenca!==0);
  } else if(tipo==="auditoria") {
    const [auditorias,carros]=await Promise.all([todas("auditoria_inventario"),todas("carros","id,numero_carro,garagem_nome")]);
    const v=indexar(carros);
    linhas=auditorias.flatMap(a=>{
      const carro=v.get(a.carro_id);
      const campos={data:a.data_inventario,veiculo:carro?.numero_carro,garagem:carro?.garagem_nome};
      const detalhes=Object.entries(a.detalhes ?? {});
      return detalhes.length ? detalhes.map(([posicao,d])=>({...campos,posicao,situacao:d?.status??a.status_geral,
        descricao:[a.nome_inventario,d?.obs].filter(Boolean).join(" · ")}))
        : [{...campos,situacao:a.status_geral,descricao:a.nome_inventario}];
    });
  } else if (["localizacao","vida","sulco"].includes(tipo)) linhas=(await todas("pneus",pneus,q=>q,"uid")).map(pneu);
  else if (["calibragem","movimentos"].includes(tipo)) {
    linhas=await operacional(tipo);
    if(tipo==="calibragem") {
      const [legados,veiculos]=await Promise.all([todas("calibragem","id,id_carro,data_calibragem,responsavel"),todas("carros","id,numero_carro")]);
      const v=indexar(veiculos);
      linhas.push(...legados.map(l=>({data:l.data_calibragem,veiculo:v.get(l.id_carro)?.numero_carro,
        tipo:"Calibragem legada",responsavel:l.responsavel,detalhe:"Sem posição registrada"})));
    } else {
      const legados=await todas("movimentacoes","id,numero_fogo,data_movimento,id_carro_destino,posicao_destino,motivo_saida");
      linhas.push(...legados.map(l=>({data:l.data_movimento,fogo:l.numero_fogo,veiculo:l.id_carro_destino,posicao:l.posicao_destino,
        tipo:"Movimentação legada",detalhe:l.motivo_saida})));
    }
  } else if(tipo==="recapagens") linhas=await reformadora();
  else if(tipo==="sucateamento") linhas=await sucatas();
  else if(tipo==="motivos") linhas=await todas("pneu_motivos_sucata","*",q=>q,"codigo");
  else if(tipo==="custos"||tipo==="parcelas") linhas=await financeiro(tipo);
  else {
    const p=(await todas("pneus",pneus,q=>q.eq("Emp",filtros.empresa.trim()).eq("Nr Pneu",filtros.fogo.trim()),"uid"))[0];
    if(!p)return [];
    const [ops,coletas,fichas,custos]=await Promise.all([operacional(tipo,p.uid),reformadora(p.uid),sucatas(p.uid),financeiro("custos",p.uid)]);
    linhas=[
      ...ops,
      ...coletas.map(c=>({...c,valor:null,tipo:"Coleta",detalhe:[c.nota,c.reformadora,c.servico,c.situacao].filter(Boolean).join(" · ")})),
      ...fichas.map(c=>({...c,tipo:"Sucateamento",detalhe:[c.situacao,c.motivo].filter(Boolean).join(" · ")})),
      ...custos.map(c=>({...c,fogo:p["Nr Pneu"],tipo:"Custo faturado",detalhe:c.nota+" · "+c.descricao})),
    ];
  }
  const {inicio,fim,...outros}=filtros;
  return linhas.filter(l=>{
    if(inicio||fim) {
      if(!l.data)return false;
      const dia=dataLocal(l.data);
      if((inicio&&dia<inicio)||(fim&&dia>fim))return false;
    }
    return Object.entries(outros).every(([k,v])=>!v.trim() || String(l[k]??"").toLowerCase().includes(v.trim().toLowerCase()));
  }).sort((a,b)=>String(b.data??"").localeCompare(String(a.data??"")));
}
