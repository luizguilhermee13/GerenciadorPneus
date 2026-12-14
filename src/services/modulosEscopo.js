import {podeConsultar} from "./escopos.js";
const grupos=[
 ["Visão geral",[["indicadores","Indicadores","operacao.ler"],["pneus","Pneus","operacao.ler"],["veiculos","Veículos","operacao.ler"]]],
 ["Operação",[["operacoes","Montagens e medições","operacao.ler"],["transferencias","Transferências","operacao.ler"],["reformadora","Reformadora","operacao.ler"],["sucatas","Sucateamento","operacao.ler"],["correcoes","Correções de medições","operacao.ler"],["conferencias","Conferências de estoque","estoque.solicitar_ajuste","estoque.aprovar_ajuste"],["ajustes","Ajustes de estoque","estoque.solicitar_ajuste","estoque.aprovar_ajuste"]]],
 ["Financeiro",[["financeiro","Resumo financeiro","financeiro.ler"],["notas","Notas manuais","financeiro.registrar"],["estornos","Estornos financeiros","financeiro.ler"],["custos","Relatório de custos","financeiro.ler"],["parcelas","Relatório de parcelas","financeiro.ler"]]],
 ["Dados",[["importacoes","Importações","operacao.ler","financeiro.ler"],["eventos","Relatório de operações","operacao.ler"]]],
 ["Administração",[["usuarios","Usuários e vínculos","acessos.ler"],["auditoria","Auditoria","auditoria.ler"]]],
];
// O menu é derivado de UM vínculo atual, nunca da união de permissões.
export function modulosAutorizados(vinculo){
 return grupos.map(([titulo,modulos])=>({titulo,modulos:modulos.filter(([, ,...acoes])=>acoes.some(a=>podeConsultar(vinculo,a))).map(([id,rotulo])=>({id,rotulo}))})).filter(g=>g.modulos.length);
}
export function moduloAutorizado(grupos,preferido){
 const lista=grupos.flatMap(g=>g.modulos);
 return lista.find(m=>m.id===preferido)?.id??lista[0]?.id??null;
}
