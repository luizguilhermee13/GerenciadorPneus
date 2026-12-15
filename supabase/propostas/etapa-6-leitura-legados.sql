-- Ensaio de homologação no banco descartável. NÃO aplicar em produção.
-- Históricos legados não contêm escopo comprovado. O mapa por registro
-- é uma confirmação administrativa do conteúdo inteiro, não uma inferência
-- pelo carro, prefixo, número de fogo, nome da garagem ou responsável atual.
create table frota_acesso.auditoria_inventario_escopo (
 registro_id uuid primary key references public.auditoria_inventario(id),
 empresa text not null, garagem_id integer not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_auditoria_inventario_par_idx on frota_acesso.auditoria_inventario_escopo(empresa,garagem_id);
alter table frota_acesso.auditoria_inventario_escopo enable row level security;
revoke all on frota_acesso.auditoria_inventario_escopo from public,anon,authenticated,service_role;
grant select on frota_acesso.auditoria_inventario_escopo to authenticated;
create policy etapa6_mapa_leitura on frota_acesso.auditoria_inventario_escopo for select to authenticated
 using(frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'));
drop policy frota_acesso on public.auditoria_inventario;
create policy etapa6_legado_limite on public.auditoria_inventario as restrictive for select to authenticated
 using(exists(select from frota_acesso.auditoria_inventario_escopo m where m.registro_id=auditoria_inventario.id));
create policy etapa6_legado_leitura on public.auditoria_inventario for select to authenticated using(true);
-- Não liberar todas as colunas de uma tabela cuja estrutura real não foi confirmada.
grant select(id) on public.auditoria_inventario to authenticated;

create table frota_acesso.movimentacoes_escopo (
 registro_id uuid primary key references public.movimentacoes(id),
 empresa text not null, garagem_id integer not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_movimentacoes_par_idx on frota_acesso.movimentacoes_escopo(empresa,garagem_id);
alter table frota_acesso.movimentacoes_escopo enable row level security;
revoke all on frota_acesso.movimentacoes_escopo from public,anon,authenticated,service_role;
grant select on frota_acesso.movimentacoes_escopo to authenticated;
create policy etapa6_mapa_leitura on frota_acesso.movimentacoes_escopo for select to authenticated
 using(frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'));
drop policy frota_acesso on public.movimentacoes;
create policy etapa6_legado_limite on public.movimentacoes as restrictive for select to authenticated
 using(exists(select from frota_acesso.movimentacoes_escopo m where m.registro_id=movimentacoes.id));
create policy etapa6_legado_leitura on public.movimentacoes for select to authenticated using(true);
-- Não liberar todas as colunas de uma tabela cuja estrutura real não foi confirmada.
grant select(id) on public.movimentacoes to authenticated;

create table frota_acesso.calibragem_escopo (
 registro_id uuid primary key references public.calibragem(id),
 empresa text not null, garagem_id integer not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_calibragem_par_idx on frota_acesso.calibragem_escopo(empresa,garagem_id);
alter table frota_acesso.calibragem_escopo enable row level security;
revoke all on frota_acesso.calibragem_escopo from public,anon,authenticated,service_role;
grant select on frota_acesso.calibragem_escopo to authenticated;
create policy etapa6_mapa_leitura on frota_acesso.calibragem_escopo for select to authenticated
 using(frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'));
drop policy frota_acesso on public.calibragem;
create policy etapa6_legado_limite on public.calibragem as restrictive for select to authenticated
 using(exists(select from frota_acesso.calibragem_escopo m where m.registro_id=calibragem.id));
create policy etapa6_legado_leitura on public.calibragem for select to authenticated using(true);
-- Não liberar todas as colunas de uma tabela cuja estrutura real não foi confirmada.
grant select(id,id_carro,data_calibragem) on public.calibragem to authenticated;

-- Fica fechada a RPC de resumo legado de calibragem: reabri-la sem
-- conciliar os eventos históricos com o carro atual pode induzir erro.
-- pneus_limpeza, equipamentos e frota_registros permanecem sem acesso.
