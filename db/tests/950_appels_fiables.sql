-- Appels fiables (spec 118) : nom, refus par jeton, arrêt de la sonnerie, appel resté ouvert.

select plan(14);

create temporary table _t as
select tests.create_user('awa@example.com') as awa,
       tests.create_user('ama@example.com') as ama,
       tests.create_user('kodjo@example.com') as kodjo,
       (select id from public.zones where slug = 'be') as be,
       null::uuid as store, null::uuid as conv, null::uuid as c1, null::uuid as c2;
update _t set store = tests.open_store(kodjo, 'Étal de Kodjo', 'be');
grant select, update on _t to authenticated, anonymous;
select tests.login_as((select awa from _t));
select public.complete_profile('Awa', (select be from _t), 'client');
select tests.logout();
update _t set conv = (app.start_conversation((select awa from _t), (select store from _t)) ->> 'id')::uuid;
insert into public.push_tokens (user_id, token, platform, app)
values ((select kodjo from _t), 'jeton-kodjo-vendeuse', 'android', 'vendor'),
       ((select kodjo from _t), 'jeton-kodjo-cliente', 'android', 'client');

select tests.login_as((select awa from _t));
update _t set c1 = (public.start_call((select conv from _t), 'video') ->> 'id')::uuid;
select tests.logout();
select is((select app.render_notification(n.kind, 'fr', n.params) ->> 'title' from public.notifications n
           where n.params ->> 'call_id' = (select c1 from _t)::text), 'Awa', 'le nom de qui appelle');
select is(app.call_signal((select awa from _t), (select c1 from _t)),
  '{"status": "ringing", "tokens": ["jeton-kodjo-vendeuse"]}'::jsonb,
  'téléphones de la personne appelée, dans la bonne app');
select throws_ok($$select app.call_signal((select ama from _t), (select c1 from _t))$$, 'P0002', null,
  'hors de la conversation : refusé');

-- Refus depuis la notification.
select is(app.decline_call((select c1 from _t), gen_random_uuid()), false, 'mauvais jeton : rien');
select is((select status from public.calls where id = (select c1 from _t)), 'ringing', 'il sonne encore');
select is(app.decline_call((select c1 from _t),
  (select decline_token from public.calls where id = (select c1 from _t))), true, 'refusé avec le jeton reçu');
select is((select status from public.calls where id = (select c1 from _t)), 'declined', 'appel refusé');
select is(app.decline_call((select c1 from _t),
  (select decline_token from public.calls where id = (select c1 from _t))), false, 'jeton sans effet ensuite');
select ok(not has_function_privilege('authenticated', 'app.decline_call(uuid, uuid)', 'execute')
  and not has_function_privilege('anonymous', 'app.call_signal(uuid, uuid)', 'execute'),
  'réservé aux Functions');

-- Appel resté ouvert : le suivant passe.
select tests.login_as((select awa from _t));
update _t set c1 = (public.start_call((select conv from _t), 'audio') ->> 'id')::uuid;
select tests.login_as((select kodjo from _t));
select public.answer_call((select c1 from _t), true);
select tests.login_as((select awa from _t));
update _t set c2 = (public.start_call((select conv from _t), 'audio') ->> 'id')::uuid;
select is(public.call_state((select c1 from _t)) ->> 'status', 'ended', 'l''appel resté ouvert est clos');
select is((public.call_state((select c1 from _t)) ->> 'duration_s')::int, 0, 'sans durée inventée');
select is(public.call_state((select c2 from _t)) ->> 'status', 'ringing', 'le nouvel appel sonne');

-- Personne ne répond : l'app de qui appelle clôt, l'appel manqué part aussitôt.
select tests.logout();
update public.calls set created_at = clock_timestamp() - interval '61 seconds' where id = (select c2 from _t);
select tests.login_as((select awa from _t));
select is(public.end_call((select c2 from _t)) ->> 'status', 'missed', 'manqué après 60 s');
select tests.logout();
select is((select count(*)::int from public.notifications where kind = 'call_missed_vendor'
           and params ->> 'call_id' = (select c2 from _t)::text), 1, 'appel manqué notifié');

select * from finish();
