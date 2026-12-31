-- Le point exact partout (spec 120) : Composer, recette, liste, vidéos, stories, achats groupés et
-- suggestions suivent le point choisi ; sans point, le quartier sert comme avant.

select plan(22);

create temporary table _t as
select tests.create_user('ama120@example.com') as ama,
       tests.create_user('afi120@example.com') as afi,
       tests.create_user('awa120@example.com') as awa,
       (select id from public.zones where slug = 'tokoin') as tokoin,
       '97000000-0000-4000-8000-000000000001'::uuid as product_a,
       '97000000-0000-4000-8000-000000000002'::uuid as product_b,
       '97000000-0000-4000-8000-000000000003'::uuid as video,
       '97000000-0000-4000-8000-000000000004'::uuid as story,
       null::uuid as store_a, null::uuid as store_b, null::uuid as list,
       6.153::numeric as lat, 1.219::numeric as lng, 6.60::numeric as far_lat, 1.21::numeric as far_lng;
update _t set store_a = tests.open_store(ama, 'Chez Ama 120', 'tokoin'),
              store_b = tests.open_store(afi, 'Chez Afi 120', 'tokoin');
grant select, update on _t to authenticated, anonymous;

create function pg_temp.sell(p_user uuid, p_store uuid, p_product uuid) returns void language plpgsql as $$
begin
  perform tests.login_as(p_user);
  perform public.save_product(jsonb_build_object('id', p_product, 'name', 'Zogbon frais 120',
    'category_id', (select id from public.categories where slug = 'tomates'), 'price_minor', 500,
    'photo_keys', jsonb_build_array('stores/' || p_store || '/products/' || p_product || '.jpg'),
    'variants', jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'stock_quantity', 50))));
  perform public.publish_product(p_product);
  perform tests.logout();
end $$;
select pg_temp.sell(ama, store_a, product_a) from _t;

insert into public.contents (id, store_id, kind, media_key, media_type, caption, servings, ingredients)
select video, store_a, 'video', 'stores/' || store_a || '/contents/' || video || '.mp4', 'video', 'Zogbon', 4,
       '[{"label": "Zogbon", "query": "zogbon", "quantity": 1}]' from _t;
insert into public.contents (id, store_id, kind, media_key, media_type, caption, expires_at)
select story, store_a, 'story', 'stores/' || store_a || '/contents/' || story || '.jpg', 'image', 'Arrivage',
       now() + interval '20 hours' from _t;
insert into public.content_products (content_id, product_id, sort) select video, product_a, 0 from _t;

select tests.login_as((select awa from _t));
select public.complete_profile('Awa', (select tokoin from _t), 'client');
update _t set list = (public.save_shopping_list(
  '{"name": "Samedi", "items": [{"label": "Zogbon", "query": "zogbon"}]}') ->> 'id')::uuid;

create function pg_temp.has(p_list jsonb, p_id uuid) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(p_list) x where (x ->> 'id')::uuid = p_id) $$;

-- Critère 2 : recette et liste de courses.
select is((public.recipe_basket((select video from _t), (select tokoin from _t), null, (select lat from _t),
  (select lng from _t)) ->> 'item_count')::int, 1, 'recette : produit proposé sur place');
select is((public.recipe_basket((select video from _t), (select tokoin from _t), null, (select far_lat from _t),
  (select far_lng from _t)) ->> 'item_count')::int, 0, 'recette : rien à 50 km, même quartier de repère');
select is((public.shopping_list_proposal((select list from _t), (select tokoin from _t), (select lat from _t),
  (select lng from _t)) ->> 'item_count')::int, 1, 'liste : produit proposé sur place');
select is(public.shopping_list_proposal((select list from _t), (select tokoin from _t), (select far_lat from _t),
  (select far_lng from _t)) -> 'missing', '["Zogbon"]'::jsonb, 'liste : introuvable à 50 km');

-- Critère 3 : vidéos et stories.
select ok(pg_temp.has(public.content_feed((select tokoin from _t), p_limit => 20, p_latitude => (select lat from _t),
  p_longitude => (select lng from _t)), (select video from _t)), 'vidéos : présente sur place');
select ok(not pg_temp.has(public.content_feed((select tokoin from _t), p_limit => 20,
  p_latitude => (select far_lat from _t), p_longitude => (select far_lng from _t)), (select video from _t)),
  'vidéos : absente à 50 km');
select ok(pg_temp.has(public.content_feed_ranked((select tokoin from _t), 'near', p_limit => 20,
  p_latitude => (select lat from _t), p_longitude => (select lng from _t)), (select video from _t)),
  '« Près de moi » : présente sur place');
select ok(not pg_temp.has(public.content_feed_ranked((select tokoin from _t), 'near', p_limit => 20,
  p_latitude => (select far_lat from _t), p_longitude => (select far_lng from _t)), (select video from _t)),
  '« Près de moi » : absente à 50 km');
create function pg_temp.has_story(p_list jsonb) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(p_list) x
                 where (x -> 'store' ->> 'id')::uuid = (select store_a from _t)) $$;
select ok(pg_temp.has_story(public.content_stories((select tokoin from _t), now(), (select lat from _t),
  (select lng from _t))), 'story : présente sur place');
select ok(not pg_temp.has_story(public.content_stories((select tokoin from _t), now(), (select far_lat from _t),
  (select far_lng from _t))), 'story : absente à 50 km');

-- Critère 4 : suggestions et achats groupés.
select is(jsonb_array_length(public.search_suggestions('zogb', (select tokoin from _t), (select lat from _t),
  (select lng from _t))), 1, 'suggestion : sur place');
select is(jsonb_array_length(public.search_suggestions('zogb', (select tokoin from _t), (select far_lat from _t),
  (select far_lng from _t))), 0, 'suggestion : aucune à 50 km');
select tests.login_as((select ama from _t));
select public.create_group_offer((select product_a from _t), 400, 5, 3, 200);
select tests.login_as((select awa from _t));
select is(jsonb_array_length(public.group_offers_near((select tokoin from _t), (select lat from _t),
  (select lng from _t))), 1, 'achat groupé : sur place');
select is(jsonb_array_length(public.group_offers_near((select tokoin from _t), (select far_lat from _t),
  (select far_lng from _t))), 0, 'achat groupé : aucun à 50 km');
select tests.logout();

-- Critère 1 : Composer.
create function pg_temp.pick(p_lat numeric, p_lng numeric) returns jsonb language sql as $$
  select app.copilot_pick((select tokoin from _t), '[{"label": "Zogbon", "query": "zogbon", "quantity": 1}]',
    7, p_lat, p_lng) $$;
select is(pg_temp.pick((select lat from _t), (select lng from _t)) -> 'missing', '[]'::jsonb, 'Composer : trouvé sur place');
select is(pg_temp.pick((select far_lat from _t), (select far_lng from _t)) -> 'missing', '["Zogbon"]'::jsonb,
  'Composer : introuvable à 50 km');

-- Critère 5 : à besoin égal, la boutique la plus proche du point.
select pg_temp.sell(afi, store_b, product_b) from _t;
insert into public.store_pickup_addresses (store_id, contact_phone, address, latitude, longitude)
select store_a, '+22890000001', 'Portail vert', 6.153, 1.219 from _t
union all select store_b, '+22890000002', 'Portail bleu', 6.170, 1.219 from _t
on conflict (store_id) do update set latitude = excluded.latitude, longitude = excluded.longitude;
select is(pg_temp.pick(6.1531, 1.219) -> 'stores' -> 0 ->> 'id', (select store_a::text from _t),
  'près d''Ama : chez Ama');
select is(pg_temp.pick(6.1699, 1.219) -> 'stores' -> 0 ->> 'id', (select store_b::text from _t),
  'près d''Afi : chez Afi');
select ok(app.store_closeness((select store_a from _t), null, 6.153, 1.219) > 0.99, 'sur place : proximité 1');

-- Critère 6 : sans point, le quartier comme avant.
select is(app.copilot_pick((select tokoin from _t), '[{"label": "Zogbon", "query": "zogbon"}]') -> 'missing',
  '[]'::jsonb, 'sans point : le quartier suffit');
select is(app.store_closeness((select store_a from _t), (select tokoin from _t), null, null), 1::numeric,
  'sans point : même quartier = 1');

-- Critère 8 : aucun point dans les événements.
select is((select count(*)::int from public.events where actor_id = (select awa from _t)
           and props::text ~ '(latitude|longitude|6\.153|6\.60)'), 0, 'aucune position dans les événements');

select * from finish();
