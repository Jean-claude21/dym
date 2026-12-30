-- Acceptation des conditions (0106) : datée, rejouable, privée.
select plan(9);

create temp table _t as select
  tests.create_user('awa-cgu@test.dev') as awa,
  tests.create_user('esi-cgu@test.dev') as esi;
grant select on _t to authenticated, anonymous;

select tests.login_as((select awa from _t));
select isnt(public.accept_terms('client'), null, 'acceptation datée');
select is(
  (select version from public.legal_acceptances),
  (select version from public.legal_versions order by published_at desc, version desc limit 1),
  'version acceptée : la dernière publiée'
);
select lives_ok($$select public.accept_terms('client')$$, 'rejouable');
select is((select count(*)::int from public.legal_acceptances), 1, 'une seule trace par version et par app');
select throws_ok($$select public.accept_terms('admin')$$, '22023', null, 'app inconnue refusée');
select throws_ok(
  $$insert into public.legal_acceptances (user_id, version, app) select awa, '2026-12-30', 'vendor' from _t$$,
  '42501', null, 'écriture directe refusée'
);

select tests.login_as((select esi from _t));
select is((select count(*)::int from public.legal_acceptances), 0, 'acceptation d''une autre personne invisible');

select tests.login_anonymous();
select throws_ok($$select public.accept_terms('client')$$, '42501', null, 'sans session : refusé');
select throws_ok($$select * from public.legal_acceptances$$, '42501', null, 'sans session : lecture refusée');
select * from finish();
