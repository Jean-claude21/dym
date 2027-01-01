-- Spec 121 : le livreur peut ouvrir l'itinéraire vers la boutique, pas seulement vers la cliente.
-- Copie (0108) : position du retrait, donnée au seul livreur de la course.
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
                                    where a.store_id = s.id) end,
      -- Point exact du retrait, pour « Itinéraire » ; nul s'il n'a pas été placé.
      'latitude', case when mine then (select a.latitude from public.store_pickup_addresses a
                                       where a.store_id = s.id) end,
      'longitude', case when mine then (select a.longitude from public.store_pickup_addresses a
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
