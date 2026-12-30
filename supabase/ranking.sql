create table public.ranking (
  id bigint generated always as identity primary key,
  dono text not null unique,
  nome text not null check (char_length(nome) between 1 and 18),
  pontos integer not null check (pontos >= 0),
  fas integer not null check (fas between 0 and 5000),
  mental integer not null check (mental between 0 and 100),
  final text not null,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index ranking_pontos_idx on public.ranking (pontos desc);
alter table public.ranking enable row level security;
revoke all on public.ranking from anon, authenticated;
grant select (id, nome, pontos, fas, mental, final) on public.ranking to anon, authenticated;
create policy "ranking visivel para todos" on public.ranking for select to anon, authenticated using (true);

-- Unica porta de escrita: valida os numeros e calcula os pontos no servidor.
create function public.enviar_pontuacao(p_token uuid, p_nome text, p_saldo integer, p_fas integer, p_mental integer, p_final text)
returns json language plpgsql security definer set search_path = '' as $$
declare
  v_dono text; v_nome text; v_pontos integer; v_atual public.ranking%rowtype; v_id bigint;
begin
  v_nome := btrim(regexp_replace(coalesce(p_nome, ''), '[[:cntrl:]<>]', '', 'g'));
  if p_token is null or char_length(v_nome) not between 1 and 18
     or p_saldo is null or p_saldo not between -600 and 150000
     or p_fas is null or p_fas not between 0 and 5000
     or p_mental is null or p_mental not between 0 and 100
     or p_final is null or p_final not in ('Famosa e frita','Império próprio','Fenômeno da internet','Reserva de emergência','Vida equilibrada','Sobreviveu ao mês')
  then raise exception 'pontuacao invalida' using errcode = '22023'; end if;
  v_dono := encode(sha256(convert_to(p_token::text, 'UTF8')), 'hex');
  v_pontos := greatest(0, p_saldo) + p_fas * 10 + p_mental * 50;
  select * into v_atual from public.ranking where dono = v_dono for update;
  if found then
    if v_atual.pontos >= v_pontos then return json_build_object('r', 'melhor', 'id', v_atual.id); end if;
    update public.ranking set nome = v_nome, pontos = v_pontos, fas = p_fas, mental = p_mental, final = p_final, atualizado_em = now() where id = v_atual.id;
    return json_build_object('r', 'ok', 'id', v_atual.id);
  end if;
  -- freio simples contra inundacao de registros falsos
  if (select count(*) from public.ranking where criado_em > now() - interval '1 hour') >= 300 then
    raise exception 'muitos envios, tente mais tarde' using errcode = '54000';
  end if;
  insert into public.ranking (dono, nome, pontos, fas, mental, final) values (v_dono, v_nome, v_pontos, p_fas, p_mental, p_final) returning id into v_id;
  return json_build_object('r', 'ok', 'id', v_id);
end $$;
revoke all on function public.enviar_pontuacao(uuid, text, integer, integer, integer, text) from public;
grant execute on function public.enviar_pontuacao(uuid, text, integer, integer, integer, text) to anon, authenticated;
