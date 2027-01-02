-- Une boutique ouverte passe devant une boutique fermée, même plus proche (spec 122).

select plan(4);

create temporary table _t as
select tests.create_user('ama122@example.com') as ama, tests.create_user('afi122@example.com') as afi,
       (select id from public.zones where slug = 'tokoin') as tokoin, null::uuid as store_a, null::uuid as store_b;
update _t set store_a = tests.open_store(ama, 'Chez Ama 122', 'tokoin'),
              store_b = tests.open_store(afi, 'Chez Afi 122', 'tokoin');

-- Ouvertes à toute heure : le résultat ne dépend pas du jour où le test tourne.
delete from public.store_hours where store_id in (select store_a from _t union select store_b from _t);
insert into public.store_hours (store_id, weekday, opens_at, closes_at)
select s, d, '00:00', '24:00' from _t, unnest(array[store_a, store_b]) s, generate_series(1, 7) d;

create function pg_temp.sell(p_user uuid, p_store uuid, p_product uuid) returns void language plpgsql as $$
begin
  perform tests.login_as(p_user);
  perform public.save_product(jsonb_build_object('id', p_product, 'name', 'Zogbon frais 122',
    'category_id', (select id from public.categories where slug = 'tomates'), 'price_minor', 500,
    'photo_keys', jsonb_build_array('stores/' || p_store || '/products/' || p_product || '.jpg'),
    'variants', jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'stock_quantity', 50))));
  perform public.publish_product(p_product);
  perform tests.logout();
end $$;
select pg_temp.sell(ama, store_a, '98000000-0000-4000-8000-000000000001') from _t;
select pg_temp.sell(afi, store_b, '98000000-0000-4000-8000-000000000002') from _t;
insert into public.store_pickup_addresses (store_id, contact_phone, address, latitude, longitude)
select store_a, '+22890000001', 'Portail vert', 6.153, 1.219 from _t
union all select store_b, '+22890000002', 'Portail bleu', 6.170, 1.219 from _t
on conflict (store_id) do update set latitude = excluded.latitude, longitude = excluded.longitude;

create function pg_temp.pick() returns jsonb language sql as $$
  select app.copilot_pick((select tokoin from _t), '[{"label": "Zogbon", "query": "zogbon"}]', 7, 6.1531, 1.219) $$;

select is(pg_temp.pick() -> 'stores' -> 0 ->> 'id', (select store_a::text from _t),
  'les deux ouvertes : la plus proche');
update public.stores set is_open = false where id = (select store_a from _t);
select is(pg_temp.pick() -> 'stores' -> 0 ->> 'id', (select store_b::text from _t),
  'la plus proche est fermée : celle qui est ouverte');
update public.stores set is_open = false where id = (select store_b from _t);
select is((pg_temp.pick() ->> 'item_count')::int, 1, 'toutes fermées : le produit reste proposé');
select is(pg_temp.pick() -> 'missing', '[]'::jsonb, 'toutes fermées : rien n''est dit introuvable');

select * from finish();
