-- 0108 — « On livre où ? » (spec 117) : le point décide des boutiques partout (accueil, recherche,
-- rayon, fiche produit) ; le quartier reste un nom et un repère. Boutiques proches quand aucune ne
-- livre ici, recherche d'un lieu, panier vérifié au changement de lieu, commande pour un proche.

-- Quartier de la boutique, ou coché par elle.
create or replace function app.store_ticks_zone(p_store uuid, p_zone uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.stores s where s.id = p_store and s.zone_id = p_zone)
    or exists (select 1 from public.store_delivery_zones d where d.store_id = p_store and d.zone_id = p_zone)
$$;

-- La boutique livre-t-elle ici ? Avec un point : dans son rayon, à portée d'une longue distance, ou
-- dans un quartier qu'elle a coché (ou le sien). Sans point : règle du quartier, inchangée.
create or replace function app.store_serves_here(p_store uuid, p_zone uuid, p_lat numeric, p_lng numeric)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case when p_lat is null or p_lng is null then app.store_serves(p_store, p_zone)
    else app.store_serves_point(p_store, p_lat, p_lng)
      or app.store_reaches_point(p_store, p_lat, p_lng)
      or app.store_ticks_zone(p_store, p_zone) end
$$;

revoke all on function app.store_ticks_zone(uuid, uuid),
  app.store_serves_here(uuid, uuid, numeric, numeric) from public;

-- Découverte : même règle partout, et les plus proches quand aucune ne livre ici.
CREATE OR REPLACE FUNCTION public.discover_stores(p_zone uuid, p_limit integer DEFAULT 20, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with here as (
    select coalesce(p_latitude, z.latitude) as lat, coalesce(p_longitude, z.longitude) as lng
    from (select 1) one left join public.zones z on z.id = p_zone
  ),
  candidates as (
    select s.id, s.name, s.zone_id = p_zone as same_zone,
           p_latitude is not null and not (app.store_serves_point(s.id, h.lat, h.lng)
                or app.store_ticks_zone(s.id, p_zone)) as long_distance,
           app.store_open_at(s.id, p_at) as open_now, s.prep_time_minutes,
           (select app.distance_m(sp.lat, sp.lng, h.lat, h.lng)
            from app.store_point(s.id) sp where sp.lat is not null and h.lat is not null) as meters
    from public.stores s, here h
    where s.status = 'active'
      -- Au-delà du rayon : livraison longue distance sur demande (spec 096).
      and (p_zone is not null or h.lat is not null)
      and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
  )
  select jsonb_build_object(
    'estimate_minutes', (
      select min(cd.prep_time_minutes) + coalesce(max(c.delivery_minutes), 30)
      from candidates cd
      left join public.zones z on z.id = p_zone
      left join public.cities c on c.id = z.city_id
      where cd.open_now),
    'stores', coalesce((
      select jsonb_agg(app.store_summary(id, p_at)
                       || jsonb_build_object('distance_m', round(meters)::int, 'long_distance', long_distance)
                       order by open_now desc, long_distance, meters nulls last, same_zone desc, name)
      from (select * from candidates
            order by open_now desc, long_distance, meters nulls last, same_zone desc, name
            limit greatest(1, least(p_limit, 50))) t), '[]'::jsonb),
    -- « À la une » (spec 052) : boutiques sponsorisées qui livrent ici, signalées comme telles.
    'sponsored', coalesce((
      select jsonb_agg(app.store_summary(cd.id, p_at) order by cd.open_now desc, cd.name)
      from candidates cd where app.member_flag(null, cd.id, 'sponsored', p_at)), '[]'::jsonb),
    -- Aucune boutique ne livre ici (spec 117) : les plus proches, pour information.
    'nearby', case when exists (select 1 from candidates) then '[]'::jsonb else coalesce((
      select jsonb_agg(app.store_summary(id, p_at) || jsonb_build_object('distance_m', round(meters)::int)
                       order by meters)
      from (select s.id, app.distance_m(sp.lat, sp.lng, h.lat, h.lng) as meters
            from public.stores s cross join here h cross join lateral app.store_point(s.id) sp
            where s.status = 'active' and sp.lat is not null and h.lat is not null
            order by 2 limit 6) n), '[]'::jsonb) end
  )
$function$;

-- Recherche, fil et fiche : la position en plus. Une seule version de chaque fonction.
drop function public.search_catalog(text, uuid, uuid, text, bigint, bigint, boolean, text, integer, integer, timestamptz);
CREATE OR REPLACE FUNCTION public.search_catalog(p_query text DEFAULT NULL::text, p_zone uuid DEFAULT NULL::uuid, p_category uuid DEFAULT NULL::uuid, p_origin text DEFAULT NULL::text, p_min_price bigint DEFAULT NULL::bigint, p_max_price bigint DEFAULT NULL::bigint, p_available_only boolean DEFAULT false, p_sort text DEFAULT 'relevance'::text, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_query tsquery := app.expand_query(p_query, app.zone_country(p_zone));
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 50));
  v_result jsonb;
  v_norm text := app.normalize(btrim(coalesce(p_query, '')));
  -- Faute de frappe (spec 079) : rien par les mots exacts → noms proches.
  v_fuzzy boolean := false;
begin
  if p_sort not in ('relevance', 'price_asc', 'price_desc') then
    raise exception 'tri inconnu' using errcode = '22023';
  end if;
  if v_query is not null and length(v_norm) >= 3 and not exists (
    select 1 from public.products p join public.stores s on s.id = p.store_id
    where p.status = 'published' and s.status = 'active' and p.search @@ v_query
      and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
  ) then
    v_fuzzy := true;
  end if;
  with matches as (
    select p.id, p.name,
           app.product_min_price(p.id) as price,
           case when v_fuzzy then extensions.word_similarity(v_norm, app.normalize(p.name))
                when v_query is null then 0 else ts_rank(p.search, v_query) end as rank,
           -- Nom exact, puis nom qui commence par la requête : devant les synonymes.
           case when lower(p.name) = lower(btrim(coalesce(p_query, ''))) then 2
                when btrim(coalesce(p_query, '')) <> ''
                 and lower(p.name) like lower(btrim(p_query)) || '%' then 1 else 0 end as name_match
    from public.products p
    join public.stores s on s.id = p.store_id
    left join public.categories cat on cat.id = p.category_id
    where p.status = 'published' and s.status = 'active'
      and (v_query is null or p.search @@ v_query
           or (v_fuzzy and extensions.word_similarity(v_norm, app.normalize(p.name)) >= 0.45))
      and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
      and (p_category is null or p.category_id = p_category or cat.parent_id = p_category)
      and (p_origin is null or s.origin = p_origin)
      and (p_min_price is null or app.product_min_price(p.id) >= p_min_price)
      and (p_max_price is null or app.product_min_price(p.id) <= p_max_price)
      and (not p_available_only or app.product_available(p.id))
  )
  select jsonb_build_object(
    'total', (select count(*) from matches),
    -- Résultats trouvés malgré une faute : l'écran peut le dire.
    'fuzzy', v_fuzzy,
    'products', coalesce((
      select jsonb_agg(app.catalog_item(id) order by ord)
      from (
        select id, row_number() over (order by
          case when p_sort = 'price_asc' then price end asc,
          case when p_sort = 'price_desc' then price end desc,
          name_match desc, rank desc, name, id) as ord
        from matches
        order by ord
        limit v_limit offset greatest(coalesce(p_offset, 0), 0)
      ) page), '[]'::jsonb),
    'stores', case when v_query is null or coalesce(p_offset, 0) > 0 then '[]'::jsonb else coalesce((
      select jsonb_agg(app.store_summary(id, p_at) order by rank desc, name)
      from (
        select s.id, s.name,
               case when v_fuzzy then extensions.word_similarity(v_norm, app.normalize(s.name))
                    else ts_rank(s.search, v_query) end as rank
        from public.stores s
        where s.status = 'active'
          and (s.search @@ v_query
               or (v_fuzzy and extensions.word_similarity(v_norm, app.normalize(s.name)) >= 0.45))
          and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
          and (p_origin is null or s.origin = p_origin)
        order by rank desc, s.name
        limit 5
      ) t), '[]'::jsonb) end
  ) into v_result;
  return v_result;
end
$function$;
revoke all on function public.search_catalog(text, uuid, uuid, text, bigint, bigint, boolean, text, integer, integer, timestamptz, numeric, numeric) from public;
grant execute on function public.search_catalog(text, uuid, uuid, text, bigint, bigint, boolean, text, integer, integer, timestamptz, numeric, numeric)
  to anonymous, authenticated;

drop function public.home_feed(uuid, timestamptz);
CREATE OR REPLACE FUNCTION public.home_feed(p_zone uuid, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'last_order', (
      select jsonb_build_object(
        'order_id', o.id, 'store_name', s.name, 'delivered_at', o.delivered_at,
        'item_count', (select coalesce(sum(oi.quantity), 0) from public.order_items oi where oi.order_id = o.id),
        -- Spec 113 : produits de cette commande encore en vente, au prix du jour.
        'items', coalesce((
          select jsonb_agg(app.catalog_item(x.product_id) order by x.first_line)
          from (
            select oi.product_id, min(oi.id::text) as first_line
            from public.order_items oi
            join public.products p on p.id = oi.product_id
            join public.stores s2 on s2.id = p.store_id
            where oi.order_id = o.id and p.status = 'published' and s2.status = 'active'
              and app.product_available(p.id)
            group by oi.product_id
            limit 10) x), '[]'::jsonb))
      from public.orders o
      join public.purchases pu on pu.id = o.purchase_id
      join public.stores s on s.id = o.store_id
      where app.current_user_id() is not null and pu.user_id = app.current_user_id()
        and o.status = 'delivered'
      order by o.delivered_at desc nulls last, o.created_at desc
      limit 1),
    'popular', coalesce((
      select jsonb_agg(app.catalog_item(x.id) order by x.n desc, x.id)
      from (
        select p.id, sum(oi.quantity) as n
        from public.order_items oi
        join public.orders o on o.id = oi.order_id
        join public.products p on p.id = oi.product_id
        join public.stores s on s.id = p.store_id
        where o.created_at > p_at - interval '30 days'
          and p.status = 'published' and s.status = 'active'
          and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude) and app.product_available(p.id)
        group by p.id
        order by n desc, p.id
        limit 10) x), '[]'::jsonb),
    'fresh', coalesce((
      select jsonb_agg(app.catalog_item(x.id) order by x.published_at desc, x.id)
      from (
        select p.id, p.published_at
        from public.products p
        join public.stores s on s.id = p.store_id
        where p.status = 'published' and s.status = 'active'
          and p.published_at > p_at - interval '14 days'
          and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude) and app.product_available(p.id)
        order by p.published_at desc, p.id
        limit 10) x), '[]'::jsonb))
$function$;
revoke all on function public.home_feed(uuid, timestamptz, numeric, numeric) from public;
grant execute on function public.home_feed(uuid, timestamptz, numeric, numeric) to anonymous, authenticated;

drop function public.product_page(uuid, uuid, timestamptz);
CREATE OR REPLACE FUNCTION public.product_page(p_product uuid, p_zone uuid DEFAULT NULL::uuid, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select app.catalog_item(p.id) || jsonb_build_object(
    'description', p.description,
    'photo_keys', coalesce((select jsonb_agg(f.object_key order by f.sort)
                            from public.product_photos f where f.product_id = p.id), '[]'::jsonb),
    'variants', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', v.id, 'label', v.label,
        'price_minor', app.eom_price(coalesce(v.price_minor, p.price_minor), p.id),
        'available', p.is_available and (v.stock_quantity is null or v.stock_quantity > 0))
        order by v.sort, v.created_at)
      from public.product_variants v where v.product_id = p.id), '[]'::jsonb),
    'store', app.store_summary(p.store_id, p_at),
    'zone_name', (select z.name from public.zones z where z.id = p_zone),
    'serves_zone', app.store_serves_here(p.store_id, p_zone, p_latitude, p_longitude),
    -- Marchandage (spec 050) : possible ou non, jamais la limite de la vendeuse.
    'can_haggle', app.haggle_percent(p.id) is not null
  )
  from public.products p
  join public.stores s on s.id = p.store_id
  where p.id = p_product and p.status = 'published' and s.status = 'active'
$function$;
revoke all on function public.product_page(uuid, uuid, timestamptz, numeric, numeric) from public;
grant execute on function public.product_page(uuid, uuid, timestamptz, numeric, numeric) to anonymous, authenticated;

-- Lieux connus dont le nom ressemble à la recherche, tous pays ouverts : la carte s'y ouvre.
create or replace function public.search_places(p_query text, p_limit integer default 8)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  with q as (select app.normalize(btrim(coalesce(p_query, ''))) as text),
  found as (
    select z.id, z.name, c.name as city_name, c.country_code, z.latitude, z.longitude,
           case when app.normalize(z.name) = q.text then 4
                when app.normalize(z.name) like q.text || '%' then 3
                when app.normalize(c.name) like q.text || '%' then 2
                else 0 end
           + extensions.word_similarity(q.text, app.normalize(z.name || ' ' || c.name)) as score
    from q, public.zones z join public.cities c on c.id = z.city_id
    where length(q.text) >= 2 and z.is_active and z.latitude is not null and app.city_is_visible(c.id)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'zone_id', id, 'name', name, 'city_name', city_name, 'country_code', country_code,
      'latitude', latitude, 'longitude', longitude) order by score desc, name, id), '[]'::jsonb)
  from (select * from found where score >= 0.5 order by score desc, name, id
        limit greatest(1, least(coalesce(p_limit, 8), 20))) t
$$;
revoke all on function public.search_places(text, integer) from public;
grant execute on function public.search_places(text, integer) to anonymous, authenticated;

-- Lieu sous l'épingle : son nom, son pays, et combien de boutiques y livrent.
create or replace function public.place_preview(p_latitude numeric, p_longitude numeric)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select z.value || jsonb_build_object('store_count', (
    select count(*) from public.stores s
    where s.status = 'active'
      and app.store_serves_here(s.id, (z.value ->> 'zone_id')::uuid, p_latitude, p_longitude)))
  from (select public.nearest_zone(p_latitude, p_longitude) as value) z
  where z.value is not null
$$;
revoke all on function public.place_preview(numeric, numeric) from public;
grant execute on function public.place_preview(numeric, numeric) to anonymous, authenticated;

-- Boutiques de mon panier qui ne livrent pas ce lieu (avant d'en changer).
create or replace function public.cart_unserved(p_zone uuid, p_latitude numeric, p_longitude numeric)
returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'item_count', t.items)
                            order by t.name, t.id), '[]'::jsonb)
  from (
    select s.id, s.name, sum(ci.quantity) as items
    from public.carts c
    join public.cart_items ci on ci.cart_id = c.id
    join public.product_variants v on v.id = ci.variant_id
    join public.products p on p.id = v.product_id
    join public.stores s on s.id = p.store_id
    where c.user_id = app.require_user()
      and not app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
    group by s.id, s.name) t
$$;
revoke all on function public.cart_unserved(uuid, numeric, numeric) from public;
grant execute on function public.cart_unserved(uuid, numeric, numeric) to authenticated;

-- Retire de mon panier les produits de ces boutiques, à la demande de la cliente.
create or replace function public.cart_remove_stores(p_stores uuid[]) returns void
language sql security definer set search_path = ''
as $$
  delete from public.cart_items ci
  using public.carts c, public.product_variants v, public.products p
  where c.user_id = app.require_user() and ci.cart_id = c.id
    and v.id = ci.variant_id and p.id = v.product_id and p.store_id = any(coalesce(p_stores, '{}'))
$$;
revoke all on function public.cart_remove_stores(uuid[]) from public;
grant execute on function public.cart_remove_stores(uuid[]) to authenticated;

-- ------------------------------------------------------------------ pour un proche

-- Nom de la personne qui reçoit, quand ce n'est pas la cliente ; le téléphone est alors le sien.
alter table public.customer_addresses add column recipient_name text
  check (recipient_name is null or length(btrim(recipient_name)) between 2 and 60);

CREATE OR REPLACE FUNCTION public.my_addresses()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id, 'kind', a.kind, 'label', a.label, 'zone_id', a.zone_id,
    'zone_name', z.name, 'city_name', c.name, 'country_code', c.country_code,
    'landmark', a.landmark, 'phone', a.phone, 'recipient_name', a.recipient_name,
    'latitude', a.latitude, 'longitude', a.longitude, 'is_default', a.is_default)
    order by a.is_default desc, a.created_at desc), '[]'::jsonb)
  from public.customer_addresses a
  join public.zones z on z.id = a.zone_id
  join public.cities c on c.id = z.city_id
  where a.user_id = app.require_user()
$function$;

CREATE OR REPLACE FUNCTION public.save_address(p_address jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := app.require_user();
  v_id uuid := (p_address ->> 'id')::uuid;
  v_zone uuid := (p_address ->> 'zone_id')::uuid;
  v_owner uuid;
  v_default boolean;
begin
  if v_id is null then
    raise exception 'identifiant obligatoire' using errcode = '22023';
  end if;
  select user_id into v_owner from public.customer_addresses where id = v_id;
  if v_owner is not null and v_owner <> v_user then
    raise exception 'adresse d''une autre personne' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.zones z where z.id = v_zone and z.is_active and app.city_is_visible(z.city_id)
  ) then
    raise exception 'quartier inactif' using errcode = '22023';
  end if;
  if v_owner is null and (select count(*) from public.customer_addresses where user_id = v_user) >= 20 then
    raise exception '20 adresses au plus' using errcode = '22023';
  end if;
  -- La première adresse est l'habituelle. Celle d'un proche ne le reste pas dès que la cliente
  -- enregistre la sienne.
  v_default := coalesce((p_address ->> 'is_default')::boolean, false)
    or not exists (select 1 from public.customer_addresses where user_id = v_user and id <> v_id)
    or (v_owner is null and nullif(btrim(p_address ->> 'recipient_name'), '') is null
        and not exists (select 1 from public.customer_addresses
                        where user_id = v_user and id <> v_id and recipient_name is null));
  if v_default then
    update public.customer_addresses set is_default = false
    where user_id = v_user and is_default and id <> v_id;
  end if;

  insert into public.customer_addresses (
    id, user_id, kind, label, zone_id, landmark, phone, latitude, longitude, is_default, recipient_name)
  values (
    v_id, v_user, p_address ->> 'kind', nullif(trim(p_address ->> 'label'), ''), v_zone,
    trim(p_address ->> 'landmark'), trim(p_address ->> 'phone'),
    (p_address ->> 'latitude')::numeric, (p_address ->> 'longitude')::numeric, v_default,
    nullif(btrim(p_address ->> 'recipient_name'), ''))
  on conflict (id) do update set
    kind = excluded.kind, label = excluded.label, zone_id = excluded.zone_id,
    landmark = excluded.landmark, phone = excluded.phone,
    recipient_name = excluded.recipient_name,
    latitude = excluded.latitude, longitude = excluded.longitude,
    is_default = excluded.is_default or public.customer_addresses.is_default;
  return public.my_addresses();
end
$function$;

-- Copies : le destinataire suit l'achat, la course et la commande de la boutique.
CREATE OR REPLACE FUNCTION app.place_order(p_user uuid, p_key uuid, p_request jsonb, p_at timestamp with time zone DEFAULT now(), p_online_providers text[] DEFAULT '{}'::text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_existing uuid;
  v_cart public.carts;
  v_address public.customer_addresses;
  v_zone uuid;
  v_method public.payment_methods;
  v_quote jsonb;
  v_purchase uuid;
  v_order uuid;
  v_store jsonb;
  v_line jsonb;
  v_commission bigint;
  v_expected bigint := (p_request ->> 'expected_total_minor')::bigint;
begin
  if p_user is null or p_key is null then
    raise exception 'utilisateur et clé obligatoires' using errcode = '22023';
  end if;
  select id into v_existing from public.purchases where user_id = p_user and idempotency_key = p_key;
  if v_existing is not null then
    return jsonb_build_object('replayed', true, 'purchase', app.purchase_json(v_existing));
  end if;

  select * into v_cart from public.carts where user_id = p_user for update;
  -- Une demande concurrente avec la même clé a pu finir pendant l'attente.
  select id into v_existing from public.purchases where user_id = p_user and idempotency_key = p_key;
  if v_existing is not null then
    return jsonb_build_object('replayed', true, 'purchase', app.purchase_json(v_existing));
  end if;
  if v_cart.id is null or not exists (select 1 from public.cart_items where cart_id = v_cart.id) then
    raise exception 'cart_empty' using errcode = 'P0001';
  end if;
  -- Stocks verrouillés avant le devis : il reste vrai jusqu'à la fin.
  perform 1 from public.product_variants v
  join public.cart_items ci on ci.variant_id = v.id
  where ci.cart_id = v_cart.id
  for update of v;

  if p_request ->> 'address_id' is not null then
    v_address := app.delivery_address(p_user, (p_request ->> 'address_id')::uuid, v_cart.country_code);
  end if;
  v_zone := v_address.zone_id;
  select * into v_method from public.payment_methods where id = (p_request ->> 'payment_method_id')::uuid;
  v_quote := app.cart_quote(v_cart.id, v_zone, coalesce(p_request -> 'modes', '{}'::jsonb), v_method.id, p_at,
    v_address.latitude, v_address.longitude);

  if v_address.id is null and exists (
    select 1 from jsonb_array_elements(v_quote -> 'stores') s where s ->> 'fulfillment' = 'delivery'
  ) then
    raise exception 'address_required' using errcode = 'P0001';
  end if;
  if v_method.id is null or not exists (
    select 1 from jsonb_array_elements(v_quote -> 'payment_methods') m where (m ->> 'id')::uuid = v_method.id
  ) then
    raise exception 'payment_not_accepted' using errcode = 'P0001';
  end if;
  if (v_quote ->> 'blocking')::boolean then
    raise exception 'cart_blocked' using errcode = 'P0001';
  end if;
  -- Moyen en ligne : seulement si son fournisseur est disponible ici.
  if v_method.provider_code <> 'cash'
     and not v_method.provider_code = any(coalesce(p_online_providers, '{}')) then
    raise exception 'payment_unavailable' using errcode = 'P0001';
  end if;
  if v_expected is not null and v_expected <> (v_quote ->> 'total_minor')::bigint then
    raise exception 'total_changed' using errcode = 'P0001';
  end if;

  insert into public.purchases (
    user_id, idempotency_key, country_code, currency_code, payment_method_id, address,
    substitution_allowed, subtotal_minor, delivery_fee_minor, total_minor, payment_status)
  values (
    p_user, p_key, v_cart.country_code, v_cart.currency_code, v_method.id,
    case when v_address.id is null then null else (
      select jsonb_build_object(
        'id', v_address.id, 'kind', v_address.kind, 'label', v_address.label,
        'zone_id', z.id, 'zone_name', z.name, 'city_name', c.name,
        'landmark', v_address.landmark, 'phone', v_address.phone,
        'recipient_name', v_address.recipient_name,
        'latitude', v_address.latitude, 'longitude', v_address.longitude)
      from public.zones z join public.cities c on c.id = z.city_id where z.id = v_address.zone_id)
    end,
    coalesce((p_request ->> 'substitution_allowed')::boolean, true),
    (v_quote ->> 'subtotal_minor')::bigint, (v_quote ->> 'delivery_fee_minor')::bigint,
    (v_quote ->> 'total_minor')::bigint,
    case when v_method.provider_code = 'cash' then 'cash_on_delivery' else 'awaiting_payment' end)
  returning id into v_purchase;

  -- Moyen en ligne : première tentative, que la Function initie ensuite.
  if v_method.provider_code <> 'cash' then
    insert into public.payments (
      purchase_id, payment_method_id, provider_code, amount_minor, currency_code, idempotency_key)
    values (
      v_purchase, v_method.id, v_method.provider_code, (v_quote ->> 'total_minor')::bigint,
      v_cart.currency_code, p_key);
  end if;

  for v_store in select * from jsonb_array_elements(v_quote -> 'stores') loop
    select coalesce(sum(floor((l ->> 'amount_minor')::bigint
             * app.commission_rate(v_cart.country_code, (l ->> 'category_id')::uuid) / 10000.0)), 0)
    into v_commission
    from jsonb_array_elements(v_store -> 'lines') l;

    insert into public.orders (
      purchase_id, store_id, fulfillment, currency_code,
      subtotal_minor, delivery_fee_minor, total_minor, commission_minor)
    values (
      v_purchase, (v_store ->> 'id')::uuid, v_store ->> 'fulfillment', v_cart.currency_code,
      (v_store ->> 'subtotal_minor')::bigint, (v_store ->> 'delivery_fee_minor')::bigint,
      (v_store ->> 'subtotal_minor')::bigint + (v_store ->> 'delivery_fee_minor')::bigint,
      v_commission)
    returning id into v_order;

    for v_line in select * from jsonb_array_elements(v_store -> 'lines') loop
      insert into public.order_items (
        order_id, product_id, variant_id, product_name, variant_label, unit_label,
        unit_price_minor, quantity, amount_minor)
      values (
        v_order, (v_line ->> 'product_id')::uuid, (v_line ->> 'variant_id')::uuid,
        v_line ->> 'name', v_line ->> 'variant_label', v_line -> 'unit_label',
        (v_line ->> 'unit_price_minor')::bigint, (v_line ->> 'quantity')::smallint,
        (v_line ->> 'amount_minor')::bigint);
      update public.product_variants
      set stock_quantity = stock_quantity - (v_line ->> 'quantity')::int
      where id = (v_line ->> 'variant_id')::uuid and stock_quantity is not null;
    end loop;
  end loop;

  delete from public.cart_items where cart_id = v_cart.id;
  update public.carts set updated_at = now() where id = v_cart.id;

  perform app.emit_event(
    'order_created', p_user, 'client', 'server', v_cart.country_code, 'purchase', v_purchase::text,
    jsonb_build_object(
      'stores_count', jsonb_array_length(v_quote -> 'stores'),
      'items_count', (v_quote ->> 'item_count')::int,
      'delivery_count', (v_quote ->> 'pickup_count')::int,
      'payment_provider', v_method.provider_code));

  return jsonb_build_object('replayed', false, 'purchase', app.purchase_json(v_purchase));
end
$function$;

CREATE OR REPLACE FUNCTION app.mission_json(p_order uuid, p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'order_id', o.id, 'purchase_id', o.purchase_id, 'status', o.status, 'created_at', o.created_at,
    -- Tournée : commandes à livrer du même achat ; consignes de conservation.
    'run_size', (select count(*) from public.orders r where r.purchase_id = o.purchase_id
                 and r.fulfillment = 'delivery' and r.status not in ('refused', 'cancelled')),
    'storage', app.order_storage(o.id),
    'ready_at', o.ready_at, 'eta_at', app.order_eta(o.id),
    'scheduled_start', o.scheduled_start, 'scheduled_end', o.scheduled_end,
    -- Cash à encaisser auprès de la cliente (paiement à la livraison).
    'cash_to_collect_minor', case when pu.payment_status = 'cash_on_delivery' then o.total_minor else 0 end,
    'delivery_fee_minor', o.delivery_fee_minor, 'currency_code', o.currency_code,
    'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id),
    'store', jsonb_build_object('name', s.name,
      'zone_name', (select z.name from public.zones z where z.id = s.zone_id),
      'landmark', case when mine then (select concat_ws(' · ', a.address, a.landmark)
                                       from public.store_pickup_addresses a where a.store_id = s.id) end,
      'phone', case when mine then (select a.contact_phone from public.store_pickup_addresses a
                                    where a.store_id = s.id) end),
    'customer', jsonb_build_object(
      'zone_name', (select z.name from public.zones z where z.id = (pu.address ->> 'zone_id')::uuid),
      'first_name', case when mine then (select p.first_name from public.profiles p where p.user_id = pu.user_id) end,
      'landmark', case when mine then pu.address ->> 'landmark' end,
      'phone', case when mine then pu.address ->> 'phone' end,
      -- Commande pour un proche (spec 117) : c'est cette personne qui reçoit.
      'recipient_name', case when mine then pu.address ->> 'recipient_name' end,
      'latitude', case when mine then pu.address -> 'latitude' end,
      'longitude', case when mine then pu.address -> 'longitude' end),
    'accepted_at', oc.accepted_at,
    'next', case when mine then app.order_next_statuses('courier', o.fulfillment, o.status) else '[]'::jsonb end)
  from public.orders o
  join public.purchases pu on pu.id = o.purchase_id
  join public.stores s on s.id = o.store_id
  left join public.order_couriers oc on oc.order_id = o.id
  cross join lateral (select oc.courier_id is not distinct from p_user and oc.courier_id is not null as mine) m
  where o.id = p_order
$function$;

CREATE OR REPLACE FUNCTION app.store_order_json(p_order uuid, p_detail boolean)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'id', o.id, 'created_at', o.created_at, 'status', o.status, 'fulfillment', o.fulfillment,
    'currency_code', o.currency_code,
    'subtotal_minor', o.subtotal_minor, 'delivery_fee_minor', o.delivery_fee_minor,
    'total_minor', o.total_minor,
    'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id),
    'customer_first_name', pr.first_name,
    'zone_name', case when o.fulfillment = 'delivery' then pu.address ->> 'zone_name' end,
    'payment_status', pu.payment_status,
    'payment_method', jsonb_build_object('id', pm.id, 'country_code', pm.country_code,
                                         'provider_code', pm.provider_code,
                                         'operator_code', pm.operator_code, 'label', pm.label),
    'substitution_allowed', pu.substitution_allowed)
  || case when not p_detail then '{}'::jsonb else jsonb_build_object(
    'items', (select coalesce(jsonb_agg(jsonb_build_object(
                'product_id', i.product_id, 'variant_id', i.variant_id, 'name', i.product_name,
                'variant_label', i.variant_label, 'unit_label', i.unit_label,
                'unit_price_minor', i.unit_price_minor, 'quantity', i.quantity,
                'amount_minor', i.amount_minor) order by i.product_name), '[]'::jsonb)
              from public.order_items i where i.order_id = o.id),
    'delivery', case when o.fulfillment = 'delivery' then jsonb_build_object(
                  'zone_name', pu.address ->> 'zone_name', 'city_name', pu.address ->> 'city_name',
                  'landmark', pu.address ->> 'landmark', 'phone', pu.address ->> 'phone',
                  'recipient_name', pu.address ->> 'recipient_name',
                  'latitude', pu.address -> 'latitude', 'longitude', pu.address -> 'longitude') end,
    'payment', (select jsonb_build_object(
                  'status', pa.status, 'provider_code', pa.provider_code,
                  'amount_minor', pa.amount_minor, 'completed_at', pa.completed_at,
                  'reference', app.payment_reference(pa.id))
                from public.payments pa where pa.purchase_id = pu.id and pa.status = 'succeeded'))
  end
  from public.orders o
  join public.purchases pu on pu.id = o.purchase_id
  join public.payment_methods pm on pm.id = pu.payment_method_id
  left join public.profiles pr on pr.user_id = pu.user_id
  where o.id = p_order
$function$;

insert into public.event_names (name, emitted_by, description) values
  ('place_chosen', 'client', 'Lieu de livraison choisi : moyen et nombre de boutiques, jamais la position (spec 117)')
on conflict do nothing;
