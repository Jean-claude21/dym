-- Revue UX des lots 3 à 6 (0104) : heure estimée dès l'envoi, portrait de la vendeuse sur les
-- commandes, étiquettes d'un avis négatif, photos d'un litige, estimation DYM+.

select plan(22);

create temporary table _t as
select tests.create_user('awa@example.com') as awa,
       tests.create_user('ama@example.com') as ama,
       tests.create_user('kodjo@example.com') as kodjo,
       '2026-10-05 10:00:00+00'::timestamptz as morning,
       (select id from public.zones where slug = 'be') as be,
       '92000000-0000-4000-8000-000000000001'::uuid as igname,
       '92000000-0000-4000-8000-000000000002'::uuid as igname_tas,
       null::uuid as kodjo_store, null::uuid as order1, null::uuid as plus_plan, null::jsonb as purchase;
update _t set kodjo_store = tests.open_store(kodjo, 'Étal de Kodjo', 'be');
update _t set plus_plan = (select id from public.membership_plans where country_code = 'TG' and code = 'dym_plus');
grant select, update on _t to authenticated, anonymous;

create function pg_temp._go(p_order uuid, p_to text) returns jsonb
language sql as $$
  select app.transition_order((select kodjo from _t), p_order, p_to, (select status from public.orders where id = p_order))
$$;

select tests.login_as((select kodjo from _t));
select public.update_store('{"offers_pickup": true}');
select public.set_store_portrait('stores/' || (select kodjo_store from _t) || '/portrait.jpg');
select public.save_product(jsonb_build_object(
  'id', (select igname from _t), 'name', 'Igname', 'category_id', (select id from public.categories where slug = 'tomates'),
  'price_minor', 10000,
  'photo_keys', jsonb_build_array('stores/' || (select kodjo_store from _t) || '/products/' || (select igname from _t) || '.jpg'),
  'variants', jsonb_build_array(jsonb_build_object('id', (select igname_tas from _t), 'stock_quantity', 20))));
select public.publish_product((select igname from _t));

-- DYM+ avant toute commande : rien à rendre.
select tests.login_as((select awa from _t));
select public.complete_profile('Awa', (select be from _t), 'client');
select is((public.membership_offer('client') -> 'plans' -> 0 -> 'estimate' ->> 'value_minor')::bigint, 0::bigint,
  'DYM+ : aucune commande, rien à rendre');
select is((public.membership_offer('client') -> 'plans' -> 0 -> 'estimate' ->> 'days')::int, 30,
  'DYM+ : période de la formule');
select public.cart_add((select igname_tas from _t), 1);
select tests.logout();

-- Commande envoyée : heure estimée et portrait, par boutique.
update _t set purchase = app.place_order((select awa from _t), gen_random_uuid(), jsonb_build_object(
    'payment_method_id', (select id from public.payment_methods where country_code = 'TG' and provider_code = 'cash'),
    'modes', jsonb_build_object((select kodjo_store from _t), 'pickup')),
    (select morning from _t)) -> 'purchase';
update _t set order1 = (purchase -> 'orders' -> 0 ->> 'id')::uuid;
select ok((select (purchase -> 'orders' -> 0 ->> 'eta_at')::timestamptz > (purchase ->> 'created_at')::timestamptz
           from _t),
  'commande envoyée : heure estimée dès l''envoi');
select is((select purchase -> 'orders' -> 0 -> 'store' ->> 'portrait_key' from _t),
  'stores/' || (select kodjo_store from _t) || '/portrait.jpg', 'commande envoyée : portrait de la vendeuse');
select is((select purchase -> 'orders' -> 0 -> 'store' ->> 'zone_name' from _t),
  (select name from public.zones where slug = 'be'), 'commande envoyée : quartier de la boutique');

select tests.login_as((select awa from _t));
select is(public.my_orders() -> 0 -> 'store' ->> 'portrait_key',
  'stores/' || (select kodjo_store from _t) || '/portrait.jpg', 'mes commandes : portrait');
select tests.logout();
select is(app.order_json((select order1 from _t), 'client') -> 'store' ->> 'portrait_key',
  'stores/' || (select kodjo_store from _t) || '/portrait.jpg', 'suivi : portrait');

select pg_temp._go((select order1 from _t), 'accepted');
select pg_temp._go((select order1 from _t), 'ready');
select pg_temp._go((select order1 from _t), 'delivered');
select is(app.order_json((select order1 from _t), 'client') ->> 'eta_at', null, 'livrée : plus d''heure estimée');

-- Avis négatif : ses étiquettes ; une étiquette inconnue reste refusée.
select is(app.leave_review((select awa from _t), (select order1 from _t), 2, array['not_fresh', 'late'], null) -> 'tags',
  '["late", "not_fresh"]'::jsonb, 'avis à 2 étoiles : pas frais, en retard');

-- Litige avec photos de la commande.
select throws_ok(format($$select app.open_dispute(%L, %L, 'damaged', 'Abîmé', array[%L])$$,
  (select awa from _t), (select order1 from _t), 'orders/' || gen_random_uuid() || '/x.jpg'), '22023', null,
  'photo d''une autre commande refusée');
select throws_ok(format($$select app.open_dispute(%L, %L, 'damaged', 'Abîmé', array[%L])$$,
  (select awa from _t), (select order1 from _t), 'orders/' || (select order1 from _t) || '/../x.jpg'), '22023', null,
  'chemin détourné refusé');
select throws_ok(format($$select app.open_dispute(%L, %L, 'damaged', 'Abîmé', array[%L, %L, %L, %L])$$,
  (select awa from _t), (select order1 from _t),
  'orders/' || (select order1 from _t) || '/1.jpg', 'orders/' || (select order1 from _t) || '/2.jpg',
  'orders/' || (select order1 from _t) || '/3.jpg', 'orders/' || (select order1 from _t) || '/4.jpg'), '22023', null,
  'quatre photos : refusé');
select is(app.open_dispute((select awa from _t), (select order1 from _t), 'damaged', 'Igname abîmée',
  array['orders/' || (select order1 from _t) || '/a.jpg', 'orders/' || (select order1 from _t) || '/a.jpg']) -> 'photo_keys',
  jsonb_build_array('orders/' || (select order1 from _t) || '/a.jpg'), 'litige : photo gardée une fois');
select is(app.order_photo_keys((select kodjo from _t), (select order1 from _t)),
  array['orders/' || (select order1 from _t) || '/a.jpg'], 'la vendeuse lit la photo du litige');
select is(app.order_photo_keys((select ama from _t), (select order1 from _t)), '{}'::text[],
  'une autre personne ne lit rien');
insert into public.user_roles (user_id, role) values ((select ama from _t), 'admin');
select is(app.order_photo_reader((select ama from _t), (select order1 from _t)), 'admin',
  'l''équipe des litiges lit les photos');
select is(app.order_photo_reader((select ama from _t), gen_random_uuid()), null, 'commande inconnue : personne');
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'app' and p.proname = 'open_dispute'), 1, 'une seule signature d''ouverture');

-- DYM+ après la commande livrée : 2 % de cashback en plus sur 10 000.
select tests.login_as((select awa from _t));
select is((public.membership_offer('client') -> 'plans' -> 0 -> 'estimate' ->> 'value_minor')::bigint, 200::bigint,
  'DYM+ : ce que la formule aurait rendu');
select is((public.membership_offer('client') -> 'plans' -> 0 -> 'estimate' ->> 'order_count')::int, 1,
  'DYM+ : commandes livrées comptées');
select tests.logout();

-- Frais de livraison rendus : comptés quand la formule les rembourse.
update public.orders set fulfillment = 'delivery', delivery_fee_minor = 700, total_minor = subtotal_minor + 700
where id = (select order1 from _t);
select tests.login_as((select awa from _t));
select is((public.membership_offer('client') -> 'plans' -> 0 -> 'estimate' ->> 'value_minor')::bigint, 900::bigint,
  'DYM+ : frais de livraison et cashback');

-- Achat groupé : le quartier de la vendeuse.
select tests.logout();
select tests.login_as((select kodjo from _t));
create temporary table _g as select (public.create_group_offer((select igname from _t), 8000, 5) ->> 'id')::uuid as id;
select tests.logout();
select is(app.group_offer_json((select id from _g), (select awa from _t)) ->> 'store_zone_name',
  (select name from public.zones where slug = 'be'), 'achat groupé : quartier de la vendeuse');

select * from finish();
