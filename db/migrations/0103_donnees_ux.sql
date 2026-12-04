-- 0103 — Données pour l'UX du lot 1 (spec 113).
-- 1. Portrait de la vendeuse : photo posée par la propriétaire (clé de son dossier), montrée sur
--    les boutiques et les stories.
-- 2. « Racheter » : produits de la dernière commande livrée encore en vente, au prix du jour.

alter table public.stores add column portrait_key text
  check (portrait_key is null or (length(portrait_key) <= 300 and portrait_key like 'stores/%'));

-- La propriétaire pose ou retire son portrait ; la clé doit venir du dossier de sa boutique.
create or replace function public.set_store_portrait(p_key text) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_store uuid := app.own_store_id();
  v_key text := nullif(trim(p_key), '');
begin
  if v_key is not null and (v_key not like 'stores/' || v_store::text || '/%' or length(v_key) > 300
                            or v_key like '%..%') then
    raise exception 'invalid_portrait' using errcode = '22023';
  end if;
  update public.stores set portrait_key = v_key, updated_at = now() where id = v_store;
  return public.my_store();
end
$fn$;
revoke all on function public.set_store_portrait(text) from public;
grant execute on function public.set_store_portrait(text) to authenticated;

CREATE OR REPLACE FUNCTION app.store_summary(p_store uuid, p_at timestamp with time zone)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'id', s.id, 'name', s.name, 'description', s.description, 'origin', s.origin,
    'zone_id', s.zone_id, 'zone_name', z.name,
    'zone_latitude', z.latitude, 'zone_longitude', z.longitude,
    'latitude', (select sp.lat from app.store_point(s.id) sp),
    'longitude', (select sp.lng from app.store_point(s.id) sp),
    'delivery_radius_m', s.delivery_radius_m,
    'country_code', s.country_code, 'currency_code', s.currency_code,
    'prep_time_minutes', s.prep_time_minutes, 'offers_pickup', s.offers_pickup,
    'open_now', app.store_open_at(s.id, p_at),
    'closes_at', (select to_char(h.closes_at, 'HH24:MI') from app.store_hours_today(s.id, p_at) h
                  where h.store_id is not null),
    'delivery_minutes', s.prep_time_minutes + c.delivery_minutes,
    'cover_key', (
      select f.object_key from public.products p
      join public.product_photos f on f.product_id = p.id
      where p.store_id = s.id and p.status = 'published'
      order by p.published_at, f.sort limit 1),
    'portrait_key', s.portrait_key,
    'product_count', (select count(*) from public.products p where p.store_id = s.id and p.status = 'published'),
    'rating', (select round(avg(r.rating)::numeric, 1) from public.reviews r
               where r.store_id = s.id and r.status = 'published'),
    'review_count', (select count(*) from public.reviews r where r.store_id = s.id and r.status = 'published')
  )
  from public.stores s
  join public.zones z on z.id = s.zone_id
  join public.cities c on c.id = z.city_id
  where s.id = p_store and s.status = 'active'
$function$;

create or replace function app.content_json(p_content uuid, p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'id', c.id, 'kind', c.kind, 'media_key', c.media_key, 'media_type', c.media_type,
    'background', c.background,
    'caption', c.caption, 'status', c.status, 'created_at', c.created_at, 'expires_at', c.expires_at,
    'store', case when s.id is not null then jsonb_build_object('id', s.id, 'name', s.name, 'origin', s.origin,
      'cover_key', (select f.object_key from public.products p
                                join public.product_photos f on f.product_id = p.id
                                where p.store_id = s.id and p.status = 'published'
                                order by p.published_at, f.sort limit 1),
      'portrait_key', s.portrait_key) end,
    'author', case when cp0.user_id is not null then jsonb_build_object('id', cp0.user_id,
      'display_name', cp0.display_name, 'bio', cp0.bio) end,
    'category', (select jsonb_build_object('id', cc.id, 'slug', cc.slug, 'label', cc.label)
                 from public.content_categories cc where cc.id = c.category_id),
    'category_source', c.category_source,
    'ingredients', c.ingredients,
    'source', c.source, 'source_url', c.source_url,
    'like_count', (select count(*) from public.content_likes l where l.content_id = c.id),
    'liked', p_user is not null and exists (select 1 from public.content_likes l
                                            where l.content_id = c.id and l.user_id = p_user),
    -- Spec 101 : enregistrée, faite, vidéo adaptative.
    'saved', p_user is not null and exists (select 1 from public.content_saves v
                                            where v.content_id = c.id and v.user_id = p_user),
    'save_count', (select count(*) from public.content_saves v where v.content_id = c.id),
    'cooked', p_user is not null and exists (select 1 from public.content_cooks k
                                             where k.content_id = c.id and k.user_id = p_user),
    'cook_count', (select count(*) from public.content_cooks k where k.content_id = c.id),
    'stream_url', case when c.stream_status = 'ready' then c.stream_url end,
    -- Spec 103 : miniature choisie et nombre d'images disponibles.
    'cover_frame', c.cover_frame,
    'stream_thumb_count', coalesce(c.stream_thumb_count, 0),
    'products', coalesce((
      select jsonb_agg(app.catalog_item(cp.product_id) order by cp.sort)
      from public.content_products cp
      join public.products p on p.id = cp.product_id and p.status = 'published'
      where cp.content_id = c.id), '[]'::jsonb))
  from public.contents c left join public.stores s on s.id = c.store_id
  left join public.creator_profiles cp0 on cp0.user_id = c.author_id
  where c.id = p_content
$function$
;

create or replace function public.home_feed(p_zone uuid, p_at timestamptz default now())
returns jsonb
language sql stable security definer set search_path = ''
as $$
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
          and app.store_serves(s.id, p_zone) and app.product_available(p.id)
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
          and app.store_serves(s.id, p_zone) and app.product_available(p.id)
        order by p.published_at desc, p.id
        limit 10) x), '[]'::jsonb))
$$;
