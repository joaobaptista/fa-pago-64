create table public.ranking_semana (
  id bigint generated always as identity primary key,
  semana date not null,
  dono text not null,
  nome text not null check (char_length(nome) between 1 and 18),
  pontos integer not null check (pontos >= 0),
  fas integer not null check (fas between 0 and 5000),
  mental integer not null check (mental between 0 and 100),
  final text not null,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  unique (semana, dono)
);
create index ranking_semana_pontos_idx on public.ranking_semana (semana, pontos desc);
alter table public.ranking_semana enable row level security;
revoke all on public.ranking_semana from anon, authenticated;
grant select (id, semana, nome, pontos, fas, mental, final) on public.ranking_semana to anon, authenticated;
create policy "ranking semanal visivel para todos" on public.ranking_semana for select to anon, authenticated using (true);

create or replace function public.enviar_pontuacao(p_token uuid, p_nome text, p_saldo integer, p_fas integer, p_mental integer, p_final text)
returns json language plpgsql security definer set search_path = '' as $$
declare
  v_dono text; v_nome text; v_pontos integer; v_atual public.ranking%rowtype; v_id bigint;
begin
  v_nome := btrim(regexp_replace(coalesce(p_nome, ''), '[[:cntrl:]<>]', '', 'g'));
  if p_token is null or char_length(v_nome) not between 1 and 18
     or p_saldo is null or p_saldo not between -600 and 150000
     or p_fas is null or p_fas not between 0 and 5000
     or p_mental is null or p_mental not between 0 and 100
     or p_final is null or p_final not in ('Famosa e frita','Império próprio','Fenômeno da internet','Reserva de emergência','Vida equilibrada','Sobreviveu ao mês','Dupla de milhões','Diplomada','Amor e boletos','Domingo em família')
  then raise exception 'pontuacao invalida' using errcode = '22023'; end if;
  v_dono := encode(sha256(convert_to(p_token::text, 'UTF8')), 'hex');
  v_pontos := greatest(0, p_saldo) + p_fas * 10 + p_mental * 50;
  select * into v_atual from public.ranking where dono = v_dono for update;
  if found then
    if v_atual.pontos >= v_pontos then return json_build_object('r', 'melhor', 'id', v_atual.id); end if;
    update public.ranking set nome = v_nome, pontos = v_pontos, fas = p_fas, mental = p_mental, final = p_final, atualizado_em = now() where id = v_atual.id;
    return json_build_object('r', 'ok', 'id', v_atual.id);
  end if;
  if (select count(*) from public.ranking where criado_em > now() - interval '1 hour') >= 300 then
    raise exception 'muitos envios, tente mais tarde' using errcode = '54000';
  end if;
  insert into public.ranking (dono, nome, pontos, fas, mental, final) values (v_dono, v_nome, v_pontos, p_fas, p_mental, p_final) returning id into v_id;
  return json_build_object('r', 'ok', 'id', v_id);
end $$;

-- A semana comeca na segunda-feira, no horario de Brasilia, e quem decide e o servidor.
create function public.enviar_semana(p_token uuid, p_semana date, p_nome text, p_saldo integer, p_fas integer, p_mental integer, p_final text)
returns json language plpgsql security definer set search_path = '' as $$
declare
  v_dono text; v_nome text; v_pontos integer; v_atual public.ranking_semana%rowtype; v_id bigint;
begin
  if p_semana is distinct from date_trunc('week', now() at time zone 'America/Sao_Paulo')::date then
    return json_build_object('r', 'encerrada');
  end if;
  v_nome := btrim(regexp_replace(coalesce(p_nome, ''), '[[:cntrl:]<>]', '', 'g'));
  if p_token is null or char_length(v_nome) not between 1 and 18
     or p_saldo is null or p_saldo not between -600 and 80000
     or p_fas is null or p_fas not between 0 and 3000
     or p_mental is null or p_mental not between 0 and 100
     or p_final is null or p_final not in ('Famosa e frita','Império próprio','Fenômeno da internet','Reserva de emergência','Vida equilibrada','Sobreviveu à semana','Dupla de milhões','Diplomada','Amor e boletos','Domingo em família')
  then raise exception 'pontuacao invalida' using errcode = '22023'; end if;
  v_dono := encode(sha256(convert_to(p_token::text, 'UTF8')), 'hex');
  v_pontos := greatest(0, p_saldo) + p_fas * 10 + p_mental * 50;
  select * into v_atual from public.ranking_semana where semana = p_semana and dono = v_dono for update;
  if found then
    if v_atual.pontos >= v_pontos then return json_build_object('r', 'melhor', 'id', v_atual.id); end if;
    update public.ranking_semana set nome = v_nome, pontos = v_pontos, fas = p_fas, mental = p_mental, final = p_final, atualizado_em = now() where id = v_atual.id;
    return json_build_object('r', 'ok', 'id', v_atual.id);
  end if;
  if (select count(*) from public.ranking_semana where criado_em > now() - interval '1 hour') >= 300 then
    raise exception 'muitos envios, tente mais tarde' using errcode = '54000';
  end if;
  insert into public.ranking_semana (semana, dono, nome, pontos, fas, mental, final) values (p_semana, v_dono, v_nome, v_pontos, p_fas, p_mental, p_final) returning id into v_id;
  return json_build_object('r', 'ok', 'id', v_id);
end $$;
revoke all on function public.enviar_semana(uuid, date, text, integer, integer, integer, text) from public;
grant execute on function public.enviar_semana(uuid, date, text, integer, integer, integer, text) to anon, authenticated;
