-- 0109 — Un quartier coché ne vaut que près de lui (spec 117). Loin de toute ville servie, le
-- quartier le plus proche n'est qu'un repère : il ne doit pas faire croire qu'une boutique livre.

-- Le point est-il dans le rayon de service de la ville de ce quartier ?
create or replace function app.zone_covers_point(p_zone uuid, p_lat numeric, p_lng numeric)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.zones z join public.cities c on c.id = z.city_id
    where z.id = p_zone
      and (z.latitude is null or z.longitude is null
           or app.distance_m(z.latitude, z.longitude, p_lat, p_lng) <= c.service_radius_m))
$$;

create or replace function app.store_serves_here(p_store uuid, p_zone uuid, p_lat numeric, p_lng numeric)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select case when p_lat is null or p_lng is null then app.store_serves(p_store, p_zone)
    else app.store_serves_point(p_store, p_lat, p_lng)
      or app.store_reaches_point(p_store, p_lat, p_lng)
      or (app.store_ticks_zone(p_store, p_zone) and app.zone_covers_point(p_zone, p_lat, p_lng)) end
$$;

revoke all on function app.zone_covers_point(uuid, numeric, numeric),
  app.store_serves_here(uuid, uuid, numeric, numeric) from public;
