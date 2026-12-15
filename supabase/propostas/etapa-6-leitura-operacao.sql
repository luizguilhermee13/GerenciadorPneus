-- Candidato exclusivamente para ensaio descartável, após etapa-6-leitura-frota.
-- Não é migração de produção. A superfície de escrita continua fechada.
-- Uma montagem só pode ser consultada se pneu e veículo estiverem no mesmo
-- par confirmado. Ter acesso aos dois pares separadamente não basta.
create policy etapa6_montagem_limite on public.pneu_montagens
  as restrictive for select to authenticated using (
    exists (
      select 1 from frota_acesso.pneus_escopo p
      join frota_acesso.carros_escopo c using (empresa,garagem_id)
      where p.pneu_uid=pneu_montagens.pneu_uid and c.carro_id=pneu_montagens.carro_id
    )
  );
create policy etapa6_classificacao_limite on public.pneu_classificacoes
  as restrictive for select to authenticated using (
    exists (select 1 from frota_acesso.pneus_escopo p
      where p.pneu_uid=pneu_classificacoes.pneu_uid)
  );

-- Eventos pertencem ao par confirmado na data do fato, não ao cadastro atual.
-- Não inferir a origem usando nomes de garagem ou a montagem atual.
-- A confirmação administrativa deve cobrir todo o conteúdo do evento,
-- inclusive identificadores de veículo e campos JSON/observação.
-- Eventos de escopo misto ou duvidoso permanecem sem mapeamento.
alter table public.pneu_eventos add constraint etapa6_evento_empresa unique (id,empresa);
create table frota_acesso.eventos_escopo (
  evento_id uuid primary key,
  empresa text not null,
  garagem_id integer not null,
  foreign key (evento_id,empresa) references public.pneu_eventos(id,empresa) on delete restrict,
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index eventos_escopo_par_idx on frota_acesso.eventos_escopo(empresa,garagem_id);
alter table frota_acesso.eventos_escopo enable row level security;
revoke all on frota_acesso.eventos_escopo from public, anon, authenticated, service_role;
grant select on frota_acesso.eventos_escopo to authenticated;
create policy etapa6_evento_mapa_leitura on frota_acesso.eventos_escopo
  for select to authenticated using (
    frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor')
  );
create policy etapa6_evento_limite on public.pneu_eventos as restrictive for select to authenticated
  using (exists (select 1 from frota_acesso.eventos_escopo e
    where e.evento_id=pneu_eventos.id and e.empresa=pneu_eventos.empresa));

-- Claims legados não concedem leitura fora das políticas restritivas.
create policy etapa6_montagem_leitura on public.pneu_montagens for select to authenticated using (true);
create policy etapa6_classificacao_leitura on public.pneu_classificacoes for select to authenticated using (true);
create policy etapa6_evento_leitura on public.pneu_eventos for select to authenticated using (true);
grant select on public.pneu_montagens, public.pneu_classificacoes, public.pneu_eventos to authenticated;

-- O resumo existente é SECURITY INVOKER e consulta somente as três tabelas
-- já limitadas (montagens, pneus, classificações). A RPC de escrita e a RPC
-- de resumo de calibragem legado continuam bloqueadas.
alter function public.resumo_pneus_montados() security invoker;
revoke all on function public.resumo_pneus_montados() from public, anon;
grant execute on function public.resumo_pneus_montados() to authenticated;
