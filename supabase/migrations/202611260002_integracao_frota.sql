-- Mantém os identificadores históricos, inclusive os que não seguem o formato empresa-fogo.
create unique index pneus_empresa_fogo_uq on public.pneus ("Emp", "Nr Pneu");

-- O gatilho antigo tentava atribuir um campo carro_id inexistente.
create or replace function public.check_estoque_venculo() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.centro_custo = 'ESTOQUE' and
      (new.posicao is null or (tg_op = 'UPDATE' and new.centro_custo is distinct from old.centro_custo
        and new.posicao is not distinct from old.posicao)) then
    new.posicao := 'ESTOQUE';
  end if;
  return new;
end;
$$;

create table public.auditoria_inventario (
  id uuid primary key default gen_random_uuid(), carro_id uuid not null references public.carros(id),
  data_inventario date not null, nome_inventario text not null, detalhes jsonb not null,
  status_geral text not null check (status_geral in ('COMPATÍVEL','DIVERGENTE'))
);
alter table public.auditoria_inventario enable row level security;
revoke all on public.auditoria_inventario from public, anon, authenticated;
grant select,insert on public.auditoria_inventario to authenticated;
create policy auditoria_operador on public.auditoria_inventario to authenticated
  using ((auth.jwt()->'app_metadata'->>'frota_operador')='true')
  with check ((auth.jwt()->'app_metadata'->>'frota_operador')='true');

create table public.pneus_limpeza (
  id uuid primary key default gen_random_uuid(), empresa text not null, numero_pneu text not null,
  localizacao text, dias_parados integer not null check (dias_parados >= 0),
  analisado boolean not null default false, foto_cadastro text, foto_movimentacao text,
  unique(empresa,numero_pneu),
  foreign key (empresa,numero_pneu) references public.pneus("Emp","Nr Pneu")
);
alter table public.pneus_limpeza enable row level security;
revoke all on public.pneus_limpeza from public, anon, authenticated;
grant select,insert,update on public.pneus_limpeza to authenticated;
create policy limpeza_operador on public.pneus_limpeza to authenticated
  using ((auth.jwt()->'app_metadata'->>'frota_operador')='true')
  with check ((auth.jwt()->'app_metadata'->>'frota_operador')='true');

create function public.registrar_coleta_frota(nota text, envio date, garagem integer,
  reformadora integer, linhas jsonb, pedido uuid) returns uuid
language plpgsql security invoker set search_path = '' as $$
declare
  p jsonb;
  emp text;
  fogo text;
begin
  if (auth.jwt()->'app_metadata'->>'frota_operador') is distinct from 'true' then
    raise exception 'Acesso de operador necessário.' using errcode='42501';
  end if;
  if nullif(trim(nota),'') is null or jsonb_array_length(linhas) < 1 or linhas is null then
    raise exception 'Informe a nota e os pneus.';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(pedido::text,1));
  if exists(select 1 from public.coletas where id=pedido) then return pedido; end if;
  insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status)
  values(pedido,nota,envio,garagem,reformadora,'ABERTA');
  for p in select value from jsonb_array_elements(linhas) loop
    emp := nullif(trim(p->>'empresa'),'');
    fogo := nullif(trim(p->>'fogo'),'');
    if emp is null or fogo is null then raise exception 'Informe empresa e número de fogo em todas as linhas.'; end if;
    insert into public.itens_coleta(id_coleta,numero_fogo,medida,marca,modelo,desenho,dot,vida,valor_reforma,motivo_saida,status_item)
    values(pedido,fogo,p->>'medida',p->>'marca',p->>'desenho',p->>'desenho',p->>'dot',p->>'vida',(p->>'preco')::numeric,p->>'motivo','NA REFORMADORA');
    insert into public.pneus(uid,"Emp","Nr Pneu",medida,marca,dot,vida,desenho)
    values(emp||'-'||fogo,emp,fogo,p->>'medida',p->>'marca',p->>'dot',p->>'vida',p->>'desenho')
    on conflict ("Emp","Nr Pneu") do update set medida=excluded.medida, marca=excluded.marca,
      dot=excluded.dot, vida=excluded.vida, desenho=excluded.desenho;
  end loop;
  return pedido;
end;
$$;
revoke all on function public.registrar_coleta_frota(text,date,integer,integer,jsonb,uuid) from public,anon;
grant execute on function public.registrar_coleta_frota(text,date,integer,integer,jsonb,uuid) to authenticated;
notify pgrst,'reload schema';
