-- « On livre où ? » (spec 117) : le point décide partout, boutiques proches, recherche d'un lieu,
-- panier vérifié au changement de lieu, commande pour un proche.

select plan(33);

update public.countries set is_active = true where code in ('TG', 'CI', 'FR');

create temporary table _t as
select tests.create_user('ama117@example.com') as ama,
       tests.create_user('awa117@example.com') as awa,
       (select id from public.zones where slug = 'tokoin') as tokoin,
       (select id from public.zones where slug = 'agoe') as agoe,
       null::uuid as store, '96000000-0000-4000-8000-000000000001'::uuid as product,
       '96000000-0000-4000-8000-000000000002'::uuid as variant,
       'b0000000-0000-4000-8000-000000000001'::uuid as mum,
       'b0000000-0000-4000-8000-000000000002'::uuid as home;
update _t set store = tests.open_store(ama, 'Chez Ama 117', 'tokoin');
grant select on _t to authenticated, anonymous;
select tests.login_as((select ama from _t));
select public.save_product(jsonb_build_object(
  'id', (select product from _t), 'name', 'Gboma du jardin 117',
  'category_id', (select id from public.categories where slug = 'tomates'), 'price_minor', 500,
  'photo_keys', jsonb_build_array('stores/' || (select store from _t) || '/products/' || (select product from _t) || '.jpg'),
  'variants', jsonb_build_array(jsonb_build_object('id', (select variant from _t), 'stock_quantity', 50))));
select public.publish_product((select product from _t));
select tests.logout();

create function pg_temp.has_store(p_list jsonb) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(p_list) s where (s ->> 'id')::uuid = (select store from _t)) $$;
create function pg_temp.has_product(p_list jsonb) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(p_list) s where (s ->> 'id')::uuid = (select product from _t)) $$;
grant execute on function pg_temp.has_store(jsonb), pg_temp.has_product(jsonb) to anonymous, authenticated;

select tests.login_anonymous();

-- Critère 3 : accueil, recherche et fiche suivent le point, pas le centre du quartier.
select ok(pg_temp.has_store(public.discover_stores((select tokoin from _t), 50, now(), 6.153, 1.219) -> 'stores'),
  'sur place : boutique affichée');
select ok(not pg_temp.has_store(public.discover_stores((select agoe from _t), 50, now(), 6.60, 1.21) -> 'stores'),
  'point à 50 km : boutique absente');
select ok(pg_temp.has_product(public.search_catalog('gboma du jardin 117', (select tokoin from _t),
  p_latitude => 6.153, p_longitude => 1.219) -> 'products'), 'recherche : produit trouvé sur place');
select ok(not pg_temp.has_product(public.search_catalog('gboma du jardin 117', (select agoe from _t),
  p_latitude => 6.60, p_longitude => 1.21) -> 'products'), 'recherche : absent à 50 km');
select ok(pg_temp.has_product(public.home_feed((select tokoin from _t), now(), 6.153, 1.219) -> 'fresh'),
  'fil : arrivage sur place');
select ok(not pg_temp.has_product(public.home_feed((select agoe from _t), now(), 6.60, 1.21) -> 'fresh'),
  'fil : absent à 50 km');
select is(public.product_page((select product from _t), (select tokoin from _t), now(), 6.153, 1.219)
  ->> 'serves_zone', 'true', 'fiche : livrée ici');
select is(public.product_page((select product from _t), (select agoe from _t), now(), 6.60, 1.21)
  ->> 'serves_zone', 'false', 'fiche : pas livrée à 50 km');

-- Critère 4 : au-delà du rayon mais à portée, longue distance signalée.
select is((select s ->> 'long_distance' from jsonb_array_elements(
    public.discover_stores((select agoe from _t), 50, now(), 6.225, 1.21) -> 'stores') s
  where (s ->> 'id')::uuid = (select store from _t)), 'true', 'à 8 km : longue distance');

-- Critère 5 : aucune boutique ici, les plus proches avec leur distance.
select is(jsonb_array_length(public.discover_stores(null, 20, now(), 45.76, 4.83) -> 'stores'), 0,
  'Lyon : aucune boutique');
select ok(jsonb_array_length(public.discover_stores(null, 20, now(), 45.76, 4.83) -> 'nearby') between 1 and 6,
  'Lyon : les plus proches proposées');
select ok((public.discover_stores(null, 20, now(), 45.76, 4.83) -> 'nearby' -> 0 ->> 'distance_m')::int > 20000,
  'avec leur vraie distance');
select is(public.discover_stores((select tokoin from _t), 20, now(), 6.153, 1.219) -> 'nearby', '[]'::jsonb,
  'boutiques sur place : pas de liste de repli');
select is(public.discover_stores((select tokoin from _t)) -> 'nearby', '[]'::jsonb, 'quartier seul : inchangé');

-- Loin de toute ville : le quartier le plus proche, même celui de la boutique, ne suffit pas (0109).
select ok(not pg_temp.has_store(public.discover_stores((select tokoin from _t), 50, now(), 6.37, 2.39) -> 'stores'),
  'à 130 km, quartier de la boutique comme repère : absente');
select is((public.place_preview(6.37, 2.39) ->> 'store_count')::int, 0, 'carte : aucune boutique annoncée');
select ok(jsonb_array_length(public.discover_stores((select tokoin from _t), 50, now(), 6.37, 2.39) -> 'nearby') > 0,
  'les plus proches sont proposées à la place');

-- Critère 7 : recherche d'un lieu, sans accent, tous pays.
select is(public.search_places('agoe') -> 0 ->> 'name', 'Agoè', 'sans accent');
select is(public.search_places('tokoi') -> 0 ->> 'country_code', 'TG', 'début de nom');
select ok(exists (select 1 from jsonb_array_elements(public.search_places('paris', 20)) p
  where p ->> 'country_code' = 'FR'), 'autre pays, par la ville');
select is(public.search_places('x'), '[]'::jsonb, 'une lettre : rien');
select is(public.search_places('zzqxwv'), '[]'::jsonb, 'lieu inconnu : rien');
select ok((public.place_preview(6.153, 1.219) ->> 'store_count')::int >= 1, 'épingle : boutiques comptées');
select is(public.place_preview(6.153, 1.219) ->> 'zone_name', 'Tokoin', 'épingle : nom du lieu');
select is((public.place_preview(45.76, 4.83) ->> 'store_count')::int, 0, 'épingle à Lyon : aucune boutique');
select throws_ok($$select public.cart_unserved(null, 6.1, 1.2)$$, '42501', null, 'panier : session exigée');
select tests.logout();

-- Critère 8 : panier rempli, nouveau lieu non livré.
select tests.login_as((select awa from _t));
select public.complete_profile('Awa', (select tokoin from _t), 'client');
select public.cart_add((select variant from _t), 2);
select is(public.cart_unserved((select agoe from _t), 6.60, 1.21),
  jsonb_build_array(jsonb_build_object('id', (select store from _t), 'name', 'Chez Ama 117', 'item_count', 2)),
  'la boutique qui ne livre pas est nommée');
select is(public.cart_unserved((select tokoin from _t), 6.153, 1.219), '[]'::jsonb, 'lieu livré : rien à signaler');
select public.cart_remove_stores(array[(select store from _t)]);
select is((public.my_cart() ->> 'item_count')::int, 0, 'retirée à la demande');

-- Critère 9 : pour un proche.
select public.save_address(jsonb_build_object('id', (select mum from _t), 'kind', 'other', 'label', 'Chez Maman',
  'zone_id', (select tokoin from _t), 'landmark', 'Portail vert', 'phone', '+228 91 11 11 11',
  'latitude', 6.153, 'longitude', 1.219, 'recipient_name', ' Afi '));
select is(public.my_addresses() -> 0 ->> 'recipient_name', 'Afi', 'nom du proche gardé');
select public.save_address(jsonb_build_object('id', (select home from _t), 'kind', 'home',
  'zone_id', (select tokoin from _t), 'landmark', 'Portail bleu', 'phone', '+228 90 00 00 00',
  'latitude', 6.153, 'longitude', 1.219));
select is(public.my_addresses() -> 0 ->> 'kind', 'home', 'la maison devient le lieu habituel');
select public.cart_add((select variant from _t), 1);
select tests.logout();
create temporary table _p as select app.place_order((select awa from _t), gen_random_uuid(), jsonb_build_object(
  'address_id', (select mum from _t),
  'payment_method_id', (select id from public.payment_methods where country_code = 'TG' and provider_code = 'cash')),
  -- Lundi, boutique ouverte.
  '2026-10-05 10:00:00+00') as v;
select is((select v -> 'purchase' -> 'address' ->> 'recipient_name' from _p), 'Afi', 'le proche est dans la commande');
select ok((select app.store_order_json(o.id, true) -> 'delivery' ->> 'recipient_name' = 'Afi'
    and app.store_order_json(o.id, true) -> 'delivery' ->> 'phone' = '+228 91 11 11 11'
  from public.orders o where o.purchase_id = (select (v -> 'purchase' ->> 'id')::uuid from _p)),
  'la boutique voit son nom et son téléphone');

select * from finish();
