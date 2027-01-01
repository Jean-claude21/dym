-- Spec 121 : livreur parti, l'heure annoncée suit sa position au lieu de l'estimation faite à
-- l'acceptation (la cliente lisait « dans 48 min » avec un livreur à 5 min). Position trop vieille
-- ou inconnue : l'estimation de départ reste.
CREATE OR REPLACE FUNCTION app.order_eta(p_order uuid)
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(
    (select now() + make_interval(mins => greatest(1, t.minutes))
     from (select (app.tracking_json(o.id, true) ->> 'eta_minutes')::int as minutes
           from public.order_couriers oc
           join public.courier_positions pos on pos.user_id = oc.courier_id
           where oc.order_id = o.id and o.status = 'out_for_delivery'
             and pos.updated_at > now() - interval '5 minutes') t
     -- Porte sans point sur la carte : pas de minutes en direct.
     where t.minutes is not null),
    o.scheduled_start, coalesce(o.accepted_at, o.created_at)
    + make_interval(mins => s.prep_time_minutes
        + case when o.fulfillment = 'delivery'
               then coalesce((select c.delivery_minutes from public.zones z
                              join public.cities c on c.id = z.city_id
                              where z.id = (pu.address ->> 'zone_id')::uuid), 0)
               else 0 end))
  from public.orders o
  join public.stores s on s.id = o.store_id
  join public.purchases pu on pu.id = o.purchase_id
  where o.id = p_order
$function$;
