import { validarPedidoCorrecao, validarDecisaoCorrecao } from "../services/correcoesEscopo.js";

const resposta=data=>({data:structuredClone(data),error:null});
const falha=(code="42501")=>({data:null,error:{code,message:"Operação indisponível."}});
const idDemo=n=>"20000000-0000-4000-8000-"+String(n).padStart(12,"0");
export function criarCorrecoesDemo(pneus,eventos) {
  // Duas montagens distintas no mesmo par permitem ensaiar ambos os tipos
  // sem violar a regra de que apenas a última medição é corrigível.
  const medicoes=[
    {evento_id:idDemo(1),empresa:"027",garagem_id:1,fogo:"00003",tipo:"sulco",dados_originais:{mm:8,km:1000}},
    {evento_id:idDemo(2),empresa:"027",garagem_id:1,fogo:"00004",tipo:"calibragem",dados_originais:{antes:90,depois:100}},
    {evento_id:idDemo(3),empresa:"027",garagem_id:1,fogo:"00003",tipo:"sulco",dados_originais:{mm:9,km:900},antiga:true},
    {evento_id:idDemo(4),empresa:"027",garagem_id:2,fogo:"00002",tipo:"sulco",dados_originais:{mm:8}},
  ].map(m=>({...m,ocorrido_em:m.antiga?"2026-12-01T09:00:00Z":"2026-12-01T10:00:00Z"}));
  const correcoes=[];
  function elegivel(m,mesmoPar){
    const p=pneus.find(p=>mesmoPar(p)&&p.fogo===m.fogo);
    return !!p && p.situacao==="MONTADO" && !m.antiga && !correcoes.some(r=>r.evento_id===m.evento_id&&r.estado==="aprovado")
      && (m.tipo!=="sulco"||p.sulco===m.dados_originais.mm);
  }
  function auditar(r,acao,usuario){
    eventos.push({chave:"correcao:"+r.id+":"+acao,modulo:"operacao",acao:"correcao_"+acao,
      empresa:r.empresa,garagem_id:r.garagem_id,ocorrido_em:new Date().toISOString(),responsavel:usuario,origem_responsavel:"usuario"});
  }
  return function rpc(nome,args,v,usuario){
    if(!["demo_listar_correcoes_medicao","medicoes_corrigidas_escopo","solicitar_correcao_medicao_escopo","decidir_correcao_medicao_escopo"].includes(nome))return undefined;
    const mesmoPar=r=>r.empresa===v.empresa&&r.garagem_id===v.garagem_id;
    const operacional=["operador","supervisor","consulta"].includes(v.perfil);
    if(!operacional)return falha();
    if(nome==="demo_listar_correcoes_medicao"){
      return resposta({correcoes:correcoes.filter(r=>mesmoPar(r)&&(v.perfil==="supervisor"||r.estado==="aprovado"||(v.perfil==="operador"&&r.solicitante===usuario))),
        elegiveis:medicoes.filter(m=>mesmoPar(m)&&elegivel(m,mesmoPar)&&!correcoes.some(r=>r.evento_id===m.evento_id&&r.estado==="pendente"))
          .map(({evento_id,tipo,fogo,dados_originais})=>({evento_id,tipo,fogo,dados_originais}))});
    }
    if(nome==="medicoes_corrigidas_escopo"){
      return resposta(medicoes.filter(mesmoPar).map(m=>{
        const r=correcoes.find(r=>r.evento_id===m.evento_id&&r.estado==="aprovado");
        return {evento_id:m.evento_id,tipo:m.tipo,ocorrido_em:m.ocorrido_em,dados_originais:m.dados_originais,
          dados_efetivos:{...m.dados_originais,...r?.proposto},correcao_id:r?.id??null};
      }).sort((a,b)=>b.ocorrido_em.localeCompare(a.ocorrido_em)||a.evento_id.localeCompare(b.evento_id)).slice(args.p_offset??0,(args.p_offset??0)+(args.p_limite??200)));
    }
    if(nome==="solicitar_correcao_medicao_escopo"){
      if(v.perfil!=="operador")return falha();
      const m=medicoes.find(m=>mesmoPar(m)&&m.evento_id===args.p_evento);
      if(!m)return falha();
      let p;
      try{p=validarPedidoCorrecao({id:args.p_id,evento:args.p_evento,tipo:m.tipo,dados:args.p_dados,motivo:args.p_motivo});}
      catch{return falha("22023");}
      const existente=correcoes.find(r=>r.id===p.id);
      if(existente)return mesmoPar(existente)&&existente.solicitante===usuario&&existente.evento_id===p.evento
        &&JSON.stringify(existente.proposto)===JSON.stringify(p.dados)&&existente.motivo===p.motivo?resposta(p.id):falha();
      if(!elegivel(m,mesmoPar)||correcoes.some(r=>r.evento_id===m.evento_id&&r.estado==="pendente"))return falha("22023");
      const original=m.tipo==="sulco"?{mm:m.dados_originais.mm}:{antes:m.dados_originais.antes,depois:m.dados_originais.depois};
      if(JSON.stringify(original)===JSON.stringify(p.dados))return falha("22023");
      const r={id:p.id,evento_id:m.evento_id,empresa:v.empresa,garagem_id:v.garagem_id,fogo:m.fogo,tipo:m.tipo,
        original,proposto:p.dados,motivo:p.motivo,solicitante:usuario,estado:"pendente",decisor:null,justificativa:null};
      correcoes.push(r);
      auditar(r,"solicitada",usuario);
      return resposta(p.id);
    }
    if(v.perfil!=="supervisor")return falha();
    let p;
    try{p=validarDecisaoCorrecao({id:args.p_id,aprovar:args.p_aprovar,justificativa:args.p_justificativa});}
    catch{return falha("22023");}
    const r=correcoes.find(r=>mesmoPar(r)&&r.id===p.id);
    if(!r||r.solicitante===usuario)return falha();
    const estado=p.aprovar?"aprovado":"rejeitado";
    if(r.estado!=="pendente")return r.estado===estado&&r.decisor===usuario&&r.justificativa===p.justificativa?resposta(r.id):falha("22023");
    if(p.aprovar){
      const m=medicoes.find(m=>mesmoPar(m)&&m.evento_id===r.evento_id);
      if(!m||!elegivel(m,mesmoPar))return falha("22023");
      if(r.tipo==="sulco")pneus.find(p=>mesmoPar(p)&&p.fogo===r.fogo).sulco=r.proposto.mm;
    }
    Object.assign(r,{estado,decisor:usuario,justificativa:p.justificativa});
    auditar(r,estado,usuario);
    return resposta(r.id);
  };
}
