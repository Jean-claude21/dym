-- 0106 — Acceptation datée des conditions d'utilisation et de la confidentialité (REGLES.md §5).
-- La version acceptée vient de la base (dernière version publiée), jamais de l'app.

create table public.legal_versions (
  version text primary key check (version ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'),
  published_at timestamptz not null default now()
);
alter table public.legal_versions enable row level security;
create policy legal_versions_read on public.legal_versions for select to authenticated, anonymous using (true);
grant select on public.legal_versions to authenticated, anonymous;
insert into public.legal_versions (version) values ('2026-12-30');

create table public.legal_acceptances (
  user_id uuid not null references neon_auth."user" (id) on delete cascade,
  version text not null references public.legal_versions (version),
  app text not null check (app in ('client', 'vendor', 'delivery')),
  accepted_at timestamptz not null default now(),
  primary key (user_id, version, app)
);
alter table public.legal_acceptances enable row level security;
create policy legal_acceptances_own_read on public.legal_acceptances for select
  to authenticated using (user_id = app.current_user_id() or app.is_admin());
grant select on public.legal_acceptances to authenticated;

-- La personne a coché la case : date et version gardées. Rejouable (la première date reste).
create or replace function public.accept_terms(p_app text) returns timestamptz
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := app.current_user_id();
  v_version text;
  v_at timestamptz;
begin
  if v_user is null then
    raise exception 'session requise' using errcode = '42501';
  end if;
  if p_app is null or p_app not in ('client', 'vendor', 'delivery') then
    raise exception 'app inconnue : %', p_app using errcode = '22023';
  end if;
  select version into v_version from public.legal_versions
  where published_at <= now() order by published_at desc, version desc limit 1;

  insert into public.legal_acceptances (user_id, version, app)
  values (v_user, v_version, p_app)
  on conflict (user_id, version, app) do nothing;

  select accepted_at into v_at from public.legal_acceptances
  where user_id = v_user and version = v_version and app = p_app;
  return v_at;
end
$$;
revoke all on function public.accept_terms(text) from public;
grant execute on function public.accept_terms(text) to authenticated;
