-- 0105 — Photos des produits dans les commandes et les listes de courses (refonte « La réponse d'abord »).
-- 1. Commande : photo de chaque article ; mes commandes : 4 photos au plus par commande.
-- 2. Liste de courses : photo d'un produit en vente qui correspond à chaque article (indicative :
--    la proposition reste composée à l'ouverture). Rien n'est enregistré dans la liste.

-- Copie (0104) : photo de l'article.
create or replace function app.order_json(p_order uuid, p_role text) returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', o.id, 'purchase_id', o.purchase_id, 'status', o.status, 'fulfillment', o.fulfillment,
    'created_at', o.created_at, 'accepted_at', o.accepted_at, 'preparing_at', o.preparing_at,
    'ready_at', o.ready_at, 'out_for_delivery_at', o.out_for_delivery_at,
    'delivered_at', o.delivered_at, 'refused_at', o.refused_at, 'cancelled_at', o.cancelled_at,
    'status_reason', o.status_reason, 'status_note', o.status_note, 'cancelled_by', o.cancelled_by,
    'cash_collected_at', o.cash_collected_at, 'refund_due', o.refund_due,
    'eta_at', case when o.status in ('pending', 'accepted', 'preparing', 'ready', 'out_for_delivery')
                   then app.order_eta(o.id) end,
    'scheduled_start', o.scheduled_start, 'scheduled_end', o.scheduled_end,
    'currency_code', o.currency_code, 'subtotal_minor', o.subtotal_minor,
    'delivery_fee_minor', o.delivery_fee_minor, 'total_minor', o.total_minor,
    'payment_status', pu.payment_status,
    'payment_method', jsonb_build_object('id', pm.id, 'country_code', pm.country_code,
                                         'provider_code', pm.provider_code,
                                         'operator_code', pm.operator_code, 'label', pm.label),
    'store', jsonb_build_object('id', s.id, 'name', s.name, 'origin', s.origin, 'zone_name', z.name,
                              'portrait_key', s.portrait_key),
    'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id),
    'items', (select coalesce(jsonb_agg(jsonb_build_object(
                'product_id', i.product_id, 'variant_id', i.variant_id, 'name', i.product_name,
                'variant_label', i.variant_label, 'unit_label', i.unit_label,
                'unit_price_minor', i.unit_price_minor, 'quantity', i.quantity,
                'amount_minor', i.amount_minor,
                'photo_key', (select f.object_key from public.product_photos f where f.product_id = i.product_id
                                order by f.sort limit 1)) order by i.product_name), '[]'::jsonb)
              from public.order_items i where i.order_id = o.id),
    'history', (select coalesce(jsonb_agg(jsonb_build_object(
                  'to_status', e.to_status, 'actor_role', e.actor_role, 'occurred_at', e.occurred_at)
                  order by e.occurred_at, e.id), '[]'::jsonb)
                from public.order_status_events e where e.order_id = o.id),
    'next_statuses', case
      when p_role = 'vendor' and o.fulfillment = 'delivery' and app.order_has_dym_courier(o.id)
        then coalesce((select jsonb_agg(x) from jsonb_array_elements(
               app.order_next_statuses(p_role, o.fulfillment, o.status)) x
             where x #>> '{}' not in ('out_for_delivery', 'delivered')), '[]'::jsonb)
      else app.order_next_statuses(p_role, o.fulfillment, o.status) end,
    -- Livreur de la commande (spec 068) : nom et téléphone pour la vendeuse
    -- et la cliente ; `is_dym` : livreur de l'app (sinon livreur externe).
    'courier', (select jsonb_build_object('name', c.name, 'phone', c.phone,
                  'assigned_at', c.assigned_at, 'is_dym', c.courier_id is not null)
                from public.order_couriers c where c.order_id = o.id),
    'substitution_allowed', pu.substitution_allowed,
    'adjustments', app.order_adjustments_json(o.id))
  from public.orders o
  join public.purchases pu on pu.id = o.purchase_id
  join public.payment_methods pm on pm.id = pu.payment_method_id
  join public.stores s on s.id = o.store_id
  join public.zones z on z.id = s.zone_id
  where o.id = p_order
$$;

-- Copie (0104) : photos des articles.
create or replace function public.my_orders(p_limit int default 50) returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', o.id, 'purchase_id', o.purchase_id, 'status', o.status, 'fulfillment', o.fulfillment,
    'created_at', o.created_at, 'delivered_at', o.delivered_at,
    'eta_at', case when o.status in ('pending', 'accepted', 'preparing', 'ready', 'out_for_delivery')
                   then app.order_eta(o.id) end,
    'scheduled_start', o.scheduled_start, 'scheduled_end', o.scheduled_end,
    'currency_code', o.currency_code, 'total_minor', o.total_minor,
    'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id),
    -- Photos des articles, sans doublon (4 au plus) : la commande se reconnaît d'un coup d'œil.
    'photo_keys', (select coalesce(jsonb_agg(k.object_key order by k.name), '[]'::jsonb) from (
        select distinct on (i.product_id) i.product_name as name, f.object_key
        from public.order_items i join public.product_photos f on f.product_id = i.product_id
        where i.order_id = o.id order by i.product_id, f.sort limit 4) k),
    'payment_status', pu.payment_status,
    'store', jsonb_build_object('id', s.id, 'name', s.name, 'origin', s.origin,
                               'portrait_key', s.portrait_key))
    order by o.created_at desc, o.id), '[]'::jsonb)
  from (select * from public.orders o
        where exists (select 1 from public.purchases p where p.id = o.purchase_id and p.user_id = app.require_user())
        order by o.created_at desc, o.id
        limit least(greatest(coalesce(p_limit, 50), 1), 200)) o
  join public.purchases pu on pu.id = o.purchase_id
  join public.stores s on s.id = o.store_id
$$;

-- Photo d'un produit en vente qui répond à une recherche, dans le quartier donné ; nulle sinon.
create or replace function app.need_photo(p_query text, p_zone uuid, p_country char(2)) returns text
language sql stable security definer set search_path = ''
as $$
  select f.object_key
  from (select app.expand_query(p_query, p_country) as q) x
  join public.products p on p.search @@ x.q
  join public.stores s on s.id = p.store_id
  join public.product_photos f on f.product_id = p.id
  where p.status = 'published' and s.status = 'active'
    and app.store_serves(s.id, p_zone)
  order by ts_rank(p.search, x.q) desc, p.id, f.sort
  limit 1
$$;
revoke all on function app.need_photo(text, uuid, char) from public;

-- Copie (0036) : photo des 4 premiers articles (ceux que l'écran montre).
create or replace function public.my_shopping_lists() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(
    app.shopping_list_json(l) || jsonb_build_object('items', (
      select jsonb_agg(case when x.ord <= 4
        then x.i || jsonb_build_object('photo_key',
               app.need_photo(x.i ->> 'query', z.zone_id, app.zone_country(z.zone_id)))
        else x.i end order by x.ord)
      from jsonb_array_elements(l.items) with ordinality as x (i, ord)))
    order by l.created_at, l.id), '[]'::jsonb)
  from public.shopping_lists l
  left join public.profiles pr on pr.user_id = l.user_id
  cross join lateral (select coalesce(l.zone_id, pr.zone_id) as zone_id) z
  where l.user_id = app.current_user_id()
$$;
