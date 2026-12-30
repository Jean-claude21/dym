-- Photos des produits dans les commandes et les listes de courses (0105).

select plan(8);

create temporary table _t as
select tests.create_user('awa@example.com') as awa,
       tests.create_user('ama@example.com') as ama,
       tests.create_user('kodjo@example.com') as kodjo,
       (select id from public.zones where slug = 'be') as be,
       (select id from public.categories where slug = 'tomates') as tomates,
       '93000000-0000-4000-8000-000000000001'::uuid as tomate,
       '93000000-0000-4000-8000-000000000002'::uuid as tomate_tas,
       null::uuid as store, null::text as photo, null::uuid as list1;
update _t set store = tests.open_store(kodjo, 'Étal de Kodjo', 'be');
update _t set photo = 'stores/' || store || '/products/' || tomate || '.jpg';
grant select, update on _t to authenticated, anonymous;

select tests.login_as((select kodjo from _t));
select public.update_store('{"offers_pickup": true}');
select public.save_product(jsonb_build_object(
  'id', (select tomate from _t), 'name', 'Tomates', 'category_id', (select tomates from _t), 'price_minor', 500,
  'photo_keys', jsonb_build_array((select photo from _t)),
  'variants', jsonb_build_array(jsonb_build_object('id', (select tomate_tas from _t), 'stock_quantity', 50))));
select public.publish_product((select tomate from _t));

select tests.login_as((select ama from _t));
select public.complete_profile('Ama', (select be from _t), 'client');
select tests.login_as((select awa from _t));
select public.complete_profile('Awa', (select be from _t), 'client');

-- Listes.
update _t set list1 = (public.save_shopping_list('{"name": "Samedi", "items": [
  {"label": "Tomates", "query": "tomate", "quantity": 2}, {"label": "Licorne", "query": "zzzz"}]}') ->> 'id')::uuid;
select is(public.my_shopping_lists() -> 0 -> 'items' -> 0 ->> 'photo_key', (select photo from _t),
  'liste : photo d''un produit en vente');
select is(public.my_shopping_lists() -> 0 -> 'items' -> 1 ->> 'photo_key', null, 'article introuvable : pas de photo');
select is(public.my_shopping_lists() -> 0 -> 'items' -> 0 ->> 'label', 'Tomates', 'articles dans le même ordre');
select public.save_shopping_list(jsonb_build_object('id', (select list1 from _t), 'name', 'Samedi',
  'items', public.my_shopping_lists() -> 0 -> 'items'));
select ok(not (select items -> 0 ? 'photo_key' from public.shopping_lists where id = (select list1 from _t)),
  'la photo n''est jamais enregistrée dans la liste');

-- Commandes.
select public.cart_add((select tomate_tas from _t), 2);
select tests.logout();
select app.place_order((select awa from _t), gen_random_uuid(), jsonb_build_object(
  'payment_method_id', (select id from public.payment_methods where country_code = 'TG' and provider_code = 'cash'),
  'modes', jsonb_build_object((select store from _t), 'pickup')), date_trunc('week', now()) - interval '7 days' + interval '10 hours');
select tests.login_as((select awa from _t));
select is(public.my_orders() -> 0 -> 'photo_keys', jsonb_build_array((select photo from _t)),
  'mes commandes : photos des articles');
select is(public.my_orders() -> 0 ->> 'total_minor', '1000', 'le total reste celui de la base');
select tests.logout();
select is(app.order_json((select o.id from public.orders o where o.store_id = (select store from _t)), 'client')
  -> 'items' -> 0 ->> 'photo_key', (select photo from _t), 'commande : photo de l''article');

-- Une autre personne ne voit rien.
select tests.login_as((select ama from _t));
select is(jsonb_array_length(public.my_orders()) + jsonb_array_length(public.my_shopping_lists()), 0,
  'Ama ne voit ni les commandes ni les listes d''Awa');

select * from finish();
