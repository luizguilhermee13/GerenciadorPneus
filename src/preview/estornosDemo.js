import { validarPedidoEstorno, validarDecisaoEstorno, validarPagamentoDemo } from "../services/estornosEscopo.js";
const resposta=data=>({data:structuredClone(data),error:null});
const falha=(code="42501")=>({data:null,error:{code,message:"Operação indisponível."}});
const uid=n=>"40000000-0000-4000-8000-"+String(n).padStart(12,"0");
const igual=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
export function criarEstornosDemo(eventos,pagador){
  const parcelas=[{id:uid(1),nota_id:uid(11),empresa:"027",garagem_id:1,valor:2300,pago_em:"2026-12-01",pago_por:pagador},
    {id:uid(2),nota_id:uid(11),empresa:"027",garagem_id:1,valor:1200,pago_em:null,pago_por:null},
    {id:uid(3),nota_id:uid(12),empresa:"027",garagem_id:2,valor:600,pago_em:"2026-12-01",pago_por:pagador},
    {id:uid(4),nota_id:uid(12),empresa:"027",garagem_id:2,valor:300,pago_em:null,pago_por:null}];
  const pagamentos=parcelas.filter(p=>p.pago_em).map((p,i)=>({id:uid(21+i),parcela_id:p.id,empresa:p.empresa,garagem_id:p.garagem_id,pagador,pedido:null,depois:structuredClone(p)}));
  const estornos=[];
  const mesmo=(r,v)=>r.empresa===v.empresa&&r.garagem_id===v.garagem_id;
  const estornado=g=>estornos.some(r=>r.pagamento_id===g.id&&r.estado==="aprovado");
  const atual=g=>parcelas.find(p=>p.id===g.parcela_id&&mesmo(p,g)&&p.pago_em&&igual(p,g.depois));
  const auditar=(r,acao,usuario,chave)=>eventos.push({chave,modulo:"financeiro",acao,empresa:r.empresa,garagem_id:r.garagem_id,
    ocorrido_em:new Date().toISOString(),responsavel:usuario,origem_responsavel:"usuario"});
  return function rpc(nome,args,v,usuario){
    if(!["resumo_financeiro_escopo","demo_contexto_estornos","listar_pagamentos_ativos_escopo","solicitar_estorno_financeiro_escopo","decidir_estorno_financeiro_escopo","pagar_parcela_pneu_escopo"].includes(nome))return undefined;
    if(v.perfil!=="financeiro")return falha();
    const ps=parcelas.filter(p=>mesmo(p,v));
    if(nome==="resumo_financeiro_escopo")return resposta({mes:ps.reduce((a,p)=>a+p.valor,0),aberto:ps.filter(p=>!p.pago_em).reduce((a,p)=>a+p.valor,0)});
    if(nome==="demo_contexto_estornos")return resposta({estornos:estornos.filter(r=>mesmo(r,v)),parcelas:ps});
    if(nome==="listar_pagamentos_ativos_escopo")return resposta(pagamentos.filter(g=>mesmo(g,v)&&!estornado(g)&&atual(g)).map(g=>{
      const p=atual(g);
      return {pagamento_id:g.id,parcela_id:p.id,nota_id:p.nota_id,pago_em:p.pago_em,pago_por:p.pago_por,valor:p.valor,
        estorno_pendente:estornos.some(r=>r.pagamento_id===g.id&&r.estado==="pendente")};
    }).slice(args.p_offset??0,(args.p_offset??0)+(args.p_limite??200)));
    if(nome==="solicitar_estorno_financeiro_escopo"){
      let p;
      try{p=validarPedidoEstorno({id:args.p_id,pagamento:args.p_pagamento,motivo:args.p_motivo});}catch{return falha("22023");}
      const anterior=estornos.find(r=>r.id===p.id);
      if(anterior)return mesmo(anterior,v)&&anterior.solicitante===usuario&&anterior.pagamento_id===p.pagamento&&anterior.motivo===p.motivo?resposta(p.id):falha();
      const g=pagamentos.find(g=>g.id===p.pagamento&&mesmo(g,v));
      if(!g)return falha();
      const parcela=atual(g);
      if(!parcela||estornado(g)||estornos.some(r=>r.pagamento_id===g.id&&r.estado==="pendente"))return falha("22023");
      const r={id:p.id,pagamento_id:g.id,parcela_id:parcela.id,nota_id:parcela.nota_id,empresa:v.empresa,garagem_id:v.garagem_id,
        solicitante:usuario,pagador:g.pagador,motivo:p.motivo,antes:structuredClone(parcela),estado:"pendente",decisor:null,justificativa:null,depois:null};
      estornos.push(r);auditar(r,"estorno_solicitado",usuario,"estorno:"+r.id+":solicitacao");return resposta(r.id);
    }
    if(nome==="decidir_estorno_financeiro_escopo"){
      let p;
      try{p=validarDecisaoEstorno({id:args.p_id,aprovar:args.p_aprovar,justificativa:args.p_justificativa});}catch{return falha("22023");}
      const r=estornos.find(r=>r.id===p.id&&mesmo(r,v));
      if(!r||[r.pagador,r.solicitante].includes(usuario))return falha();
      const estado=p.aprovar?"aprovado":"rejeitado";
      if(r.estado!=="pendente")return r.estado===estado&&r.decisor===usuario&&r.justificativa===p.justificativa?resposta(r.id):falha("22023");
      if(p.aprovar){
        const g=pagamentos.find(g=>g.id===r.pagamento_id&&mesmo(g,v));
        const parcela=g&&atual(g);
        if(!parcela||estornado(g)||!igual(parcela,r.antes))return falha("22023");
        Object.assign(parcela,{pago_em:null,pago_por:null});r.depois=structuredClone(parcela);
      }
      Object.assign(r,{estado,decisor:usuario,justificativa:p.justificativa});
      auditar(r,"estorno_"+estado,usuario,"estorno:"+r.id+":decisao");return resposta(r.id);
    }
    let p;
    try{p=validarPagamentoDemo({id:args.p_id,parcela:args.p_parcela,data:args.p_data});}catch{return falha("22023");}
    const anterior=pagamentos.find(g=>g.id===p.id);
    if(anterior){
      if(!mesmo(anterior,v)||anterior.pagador!==usuario||!igual(anterior.pedido,p))return falha();
      return estornado(anterior)?falha("22023"):resposta(p.parcela);
    }
    const parcela=ps.find(x=>x.id===p.parcela);
    if(!parcela)return falha();
    if(parcela.pago_em||p.data<"2026-12-01"||pagamentos.some(g=>g.parcela_id===parcela.id&&!estornado(g)))return falha("22023");
    Object.assign(parcela,{pago_em:p.data,pago_por:usuario});
    pagamentos.push({id:p.id,parcela_id:p.parcela,empresa:v.empresa,garagem_id:v.garagem_id,pagador:usuario,pedido:p,depois:structuredClone(parcela)});
    auditar(parcela,"pagamento",usuario,"financeiro:"+p.id);
    return resposta(parcela.id);
  };
}
