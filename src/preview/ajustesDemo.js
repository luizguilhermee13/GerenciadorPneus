import { validarPedidoAjuste, validarDecisaoAjuste } from "../services/ajustesEscopo.js";
const resposta=data=>({data:structuredClone(data),error:null});
const falha=(code="42501")=>({data:null,error:{code,message:"Ajuste indisponível."}});
const cfId=n=>"30000000-0000-4000-8000-"+String(n).padStart(12,"0");
const locais=[{nome:"Estoque",campo:"posicao",valor:"ESTOQUE"},{nome:"Prateleira A",campo:"localizacao",valor:"PRATELEIRA A"}];
const local=p=>p.posicao==="ESTOQUE"&&!p.localizacao?"Estoque":!p.posicao&&p.localizacao==="PRATELEIRA A"?"Prateleira A":null;
const snapshot=p=>({posicao:p.posicao??null,localizacao:p.localizacao??null,medida:p.medida,vida:p.vida,situacao:p.situacao});
const igual=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
export function criarAjustesDemo(pneus,eventos,fichas){
  const conferencias=[
    {id:cfId(1),empresa:"027",garagem_id:1,localizacao:"Prateleira A",medida:"275/80R22,5",sistema:2,fisico:0},
    {id:cfId(2),empresa:"027",garagem_id:1,localizacao:"Estoque",medida:"295/80R22,5",sistema:0,fisico:0},
  ];
  const ajustes=[];
  const mesmo=(r,v)=>r.empresa===v.empresa&&r.garagem_id===v.garagem_id;
  const saldo=cf=>pneus.filter(p=>mesmo(p,cf)&&p.medida===cf.medida&&local(p)===cf.localizacao).length;
  const bloqueado=p=>["MONTADO","SUCATA","NA REFORMADORA"].includes(p.situacao)||fichas.some(f=>mesmo(f,p)&&f.fogo===p.fogo&&!["cancelado","rejeitado"].includes(f.estado));
  function contexto(p,v){
    const cf=conferencias.find(c=>mesmo(c,v)&&c.id===p.conferencia);
    const pneu=pneus.find(x=>mesmo(x,v)&&x.fogo===p.fogo);
    const origem=locais.find(l=>l.nome===p.origem),destino=locais.find(l=>l.nome===p.destino);
    if(!cf||!pneu||!origem||!destino)return {erro:"42501"};
    if(bloqueado(pneu)||local(pneu)!==origem.nome||pneu.medida!==cf.medida||origem.nome===destino.nome
      ||saldo(cf)!==cf.sistema||!((cf.localizacao===origem.nome&&cf.fisico<cf.sistema)||(cf.localizacao===destino.nome&&cf.fisico>cf.sistema)))return {erro:"22023"};
    return {pneu,antes:snapshot(pneu),configuracao:{origem,destino}};
  }
  function auditar(r,acao,usuario){
    eventos.push({chave:"ajuste:"+r.id+":"+acao,modulo:"estoque",acao,empresa:r.empresa,garagem_id:r.garagem_id,
      ocorrido_em:new Date().toISOString(),responsavel:usuario,origem_responsavel:"usuario"});
  }
  return {
    pendente(v,fogo){return ajustes.some(r=>mesmo(r,v)&&r.fogo===fogo&&r.estado==="pendente");},
    rpc(nome,args,v,usuario){
      if(!["demo_contexto_ajustes","listar_ajustes_estoque_escopo","solicitar_ajuste_estoque_escopo","decidir_ajuste_estoque_escopo"].includes(nome))return undefined;
      if(!["operador","supervisor"].includes(v.perfil))return falha();
      if(nome==="listar_ajustes_estoque_escopo")return resposta(ajustes.filter(r=>mesmo(r,v)&&(v.perfil==="supervisor"||r.solicitante===usuario)));
      if(nome==="demo_contexto_ajustes"){
        const cfs=conferencias.filter(c=>mesmo(c,v));
        const elegiveis=[];
        for(const c of cfs)for(const p of pneus.filter(p=>mesmo(p,v)))for(const d of locais){
          const escolha={conferencia:c.id,fogo:p.fogo,origem:local(p),destino:d.nome};
          if(!contexto(escolha,v).erro&&!ajustes.some(r=>mesmo(r,v)&&r.fogo===p.fogo&&r.estado==="pendente"))elegiveis.push(escolha);
        }
        return resposta({conferencias:cfs.map(c=>({...c,saldo_atual:saldo(c)})),elegiveis});
      }
      if(nome==="solicitar_ajuste_estoque_escopo"){
        if(v.perfil!=="operador")return falha();
        let p;
        try{p=validarPedidoAjuste({id:args.p_id,conferencia:args.p_conferencia,fogo:args.p_fogo,origem:args.p_origem,destino:args.p_destino,motivo:args.p_motivo});}catch{return falha("22023");}
        const anterior=ajustes.find(r=>r.id===p.id);
        if(anterior)return mesmo(anterior,v)&&anterior.solicitante===usuario&&igual(anterior.pedido,p)?resposta(p.id):falha();
        const ctx=contexto(p,v);
        if(ctx.erro)return falha(ctx.erro);
        if(ajustes.some(r=>mesmo(r,v)&&r.fogo===p.fogo&&r.estado==="pendente"))return falha("23505");
        const r={...p,conferencia_id:p.conferencia,pneu_uid:v.empresa+"-"+p.fogo,empresa:v.empresa,garagem_id:v.garagem_id,solicitante:usuario,
          pedido:p,antes:ctx.antes,configuracao:ctx.configuracao,estado:"pendente",decisor:null,justificativa_decisao:null,depois:null};
        ajustes.push(r);auditar(r,"ajuste_solicitado",usuario);return resposta(r.id);
      }
      if(v.perfil!=="supervisor")return falha();
      let p;
      try{p=validarDecisaoAjuste({id:args.p_id,aprovar:args.p_aprovar,justificativa:args.p_justificativa});}catch{return falha("22023");}
      const r=ajustes.find(r=>mesmo(r,v)&&r.id===p.id);
      if(!r||r.solicitante===usuario)return falha();
      const estado=p.aprovar?"aprovado":"rejeitado";
      if(r.estado!=="pendente")return r.estado===estado&&r.decisor===usuario&&r.justificativa_decisao===p.justificativa?resposta(r.id):falha("22023");
      if(p.aprovar){
        const ctx=contexto(r.pedido,v);
        if(ctx.erro||!igual(ctx.antes,r.antes)||!igual(ctx.configuracao,r.configuracao))return falha("22023");
        const d=ctx.configuracao.destino;
        Object.assign(ctx.pneu,{posicao:d.campo==="posicao"?d.valor:null,localizacao:d.campo==="localizacao"?d.valor:null});
        r.depois=snapshot(ctx.pneu);
      }
      Object.assign(r,{estado,decisor:usuario,justificativa_decisao:p.justificativa});
      auditar(r,"ajuste_"+estado,usuario);return resposta(r.id);
    },
  };
}
