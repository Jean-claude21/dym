-- 0104 — Revue UX des lots 3 à 6 (app cliente) : données côté serveur.
-- 1. Commande envoyée : heure estimée par boutique dès l'envoi (revue O3).
-- 2. Commandes : portrait de la vendeuse (0103) avec la boutique (revue O7).
-- 3. Avis : étiquettes pour une mauvaise note (revue O8).
-- 4. Litige : jusqu'à 3 photos de la commande, lues par la cliente et la vendeuse (revue O1).
-- 5. DYM+ : ce que la formule aurait rendu à la cliente sur la dernière période (revue A1).

-- ------------------------------------------------------------------ 1, 2 · commandes

-- Copie (0063) : heure estimée et portrait par commande.
create or replace function app.purchase_json(p_purchase uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', pu.id, 'created_at', pu.created_at,
    'country_code', pu.country_code, 'currency_code', pu.currency_code,
    'payment_method', jsonb_build_object('id', pm.id, 'country_code', pm.country_code,
                                         'provider_code', pm.provider_code,
                                         'operator_code', pm.operator_code, 'label', pm.label),
    'address', pu.address, 'substitution_allowed', pu.substitution_allowed,
    'payment_status', pu.payment_status,
    'payment', (
      select jsonb_build_object(
        'id', pa.id, 'status', pa.status, 'provider_code', pa.provider_code,
        'checkout_url', pa.checkout_url, 'amount_minor', pa.amount_minor,
        'reference', app.payment_reference(pa.id), 'completed_at', pa.completed_at)
      from public.payments pa where pa.purchase_id = pu.id
      order by pa.created_at desc, pa.id limit 1),
    'subtotal_minor', pu.subtotal_minor, 'delivery_fee_minor', pu.delivery_fee_minor,
    'total_minor', pu.total_minor,
    'orders', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', o.id, 'status', o.status, 'fulfillment', o.fulfillment,
        'store', jsonb_build_object('id', s.id, 'name', s.name, 'origin', s.origin,
                                    'zone_name', z.name, 'portrait_key', s.portrait_key),
        'eta_at', case when o.status in ('pending', 'accepted', 'preparing', 'ready', 'out_for_delivery')
                       then app.order_eta(o.id) end,
        'subtotal_minor', o.subtotal_minor, 'delivery_fee_minor', o.delivery_fee_minor,
        'total_minor', o.total_minor,
        'scheduled_start', o.scheduled_start, 'scheduled_end', o.scheduled_end,
        'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id),
        'items', (select coalesce(jsonb_agg(jsonb_build_object(
                    'product_id', i.product_id, 'variant_id', i.variant_id, 'name', i.product_name,
                    'variant_label', i.variant_label, 'unit_label', i.unit_label,
                    'unit_price_minor', i.unit_price_minor, 'quantity', i.quantity,
                    'amount_minor', i.amount_minor) order by i.product_name), '[]'::jsonb)
                  from public.order_items i where i.order_id = o.id))
        order by o.total_minor desc, o.id), '[]'::jsonb)
      from public.orders o join public.stores s on s.id = o.store_id
      join public.zones z on z.id = s.zone_id
      where o.purchase_id = pu.id))
  from public.purchases pu
  join public.payment_methods pm on pm.id = pu.payment_method_id
  where pu.id = p_purchase
$$;

-- Copie (0068) : portrait de la vendeuse.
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
                'amount_minor', i.amount_minor) order by i.product_name), '[]'::jsonb)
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

-- Copie (0040) : portrait de la vendeuse.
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

-- ------------------------------------------------------------------ 3 · avis

alter table public.reviews drop constraint reviews_tags_check;
alter table public.reviews add constraint reviews_tags_check check (tags <@ array[
  'fresh', 'well_packed', 'fast', 'friendly',
  'not_fresh', 'badly_packed', 'late', 'missing_items']);

-- ------------------------------------------------------------------ 4 · litige avec photos

alter table public.disputes add column photo_keys text[] not null default '{}'
  check (cardinality(photo_keys) <= 3);

-- Copie (0014) : photos de la commande (clés de son dossier), 3 au plus.
drop function app.open_dispute(uuid, uuid, text, text);
create or replace function app.open_dispute(
  p_user uuid, p_order uuid, p_reason text, p_description text, p_photo_keys text[] default '{}'
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders;
  v_owner uuid;
  v_dispute uuid;
  v_country char(2);
  v_photos text[];
begin
  select o.* into v_order from public.orders o
  join public.purchases pu on pu.id = o.purchase_id
  where o.id = p_order and pu.user_id = p_user
  for update of o;
  if v_order.id is null then
    raise exception 'commande introuvable' using errcode = 'P0002';
  end if;
  if p_reason is null
     or p_reason not in ('missing_item', 'wrong_item', 'damaged', 'quality', 'not_delivered', 'other') then
    raise exception 'raison inconnue' using errcode = '22023';
  end if;
  if v_order.status not in ('accepted', 'preparing', 'ready', 'out_for_delivery', 'delivered')
     or (v_order.status = 'delivered' and v_order.delivered_at < now() - interval '7 days') then
    raise exception 'dispute_not_allowed' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.disputes where order_id = p_order and status = 'open') then
    raise exception 'dispute_already_open' using errcode = 'P0001';
  end if;

  v_photos := coalesce((select array_agg(distinct k) from unnest(p_photo_keys) k
                         where nullif(trim(k), '') is not null), '{}');
  if cardinality(v_photos) > 3 or exists (
       select 1 from unnest(v_photos) k
       where k not like 'orders/' || p_order::text || '/%' or length(k) > 300 or k like '%..%') then
    raise exception 'invalid_photo' using errcode = '22023';
  end if;
  insert into public.disputes (order_id, opened_by, reason, description, photo_keys)
  values (p_order, p_user, p_reason, trim(p_description), v_photos)
  returning id into v_dispute;
  insert into public.dispute_messages (dispute_id, author_role, author_id, body)
  values (v_dispute, 'client', p_user, trim(p_description));

  select owner_id into v_owner from public.stores where id = v_order.store_id;
  perform app.notify(v_owner, 'dispute_opened', 'orders', p_order, v_order.purchase_id,
    jsonb_build_object('customer_first_name', (select first_name from public.profiles where user_id = p_user),
                       'reason', p_reason));
  select country_code into v_country from public.purchases where id = v_order.purchase_id;
  perform app.emit_event('dispute_opened', p_user, 'client', 'server', v_country, 'dispute', v_dispute::text,
    jsonb_build_object('reason', p_reason, 'order_status', v_order.status,
                       'photo_count', cardinality(v_photos)));
  return app.dispute_json(v_dispute);
end
$$;

-- Copie (0014) : photos du litige.
create or replace function app.dispute_json(p_dispute uuid, p_internal boolean default false) returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'order_id', d.order_id, 'reason', d.reason, 'description', d.description,
    'status', d.status, 'resolution', d.resolution, 'refund_minor', d.refund_minor,
    'currency_code', o.currency_code, 'vendor_warned', d.vendor_warned,
    'created_at', d.created_at, 'resolved_at', d.resolved_at,
    'store_name', s.name, 'photo_keys', to_jsonb(d.photo_keys),
    'messages', (select coalesce(jsonb_agg(jsonb_build_object(
                   'id', m.id, 'author_role', m.author_role, 'body', m.body, 'created_at', m.created_at)
                   order by m.created_at, m.id), '[]'::jsonb)
                 from public.dispute_messages m where m.dispute_id = d.id))
  || case when p_internal then jsonb_build_object(
       'internal_note', d.internal_note,
       'customer_first_name', (select first_name from public.profiles where user_id = d.opened_by),
       'refunds', (select coalesce(jsonb_agg(jsonb_build_object(
                     'id', r.id, 'amount_minor', r.amount_minor, 'method', r.method, 'status', r.status,
                     'created_at', r.created_at, 'completed_at', r.completed_at) order by r.created_at), '[]'::jsonb)
                   from public.refunds r where r.dispute_id = d.id))
     else '{}'::jsonb end
  from public.disputes d
  join public.orders o on o.id = d.order_id
  join public.stores s on s.id = o.store_id
  where d.id = p_dispute
$$;

-- Qui lit les photos d'une commande : ses deux parties, et l'équipe qui traite les litiges.
create or replace function app.order_photo_reader(p_user uuid, p_order uuid) returns text
language sql stable security definer set search_path = ''
as $$
  select coalesce(app.order_party(p_user, p_order),
    case when app.user_is_admin(p_user) and app.admin_has(p_user, 'disputes.read')
              and exists (select 1 from public.orders where id = p_order)
         then 'admin' end)
$$;

-- Copie (0041) : les photos du litige se lisent comme celles des ajustements ; l'équipe aussi.
create or replace function app.order_photo_keys(p_user uuid, p_order uuid) returns text[]
language sql stable security definer set search_path = ''
as $$
  select coalesce(array_agg(k order by at), '{}')
  from (
    select a.photo_key as k, a.created_at as at from public.order_adjustments a
    where a.order_id = p_order
    union all
    select unnest(d.photo_keys), d.created_at from public.disputes d
    where d.order_id = p_order
  ) keys
  where app.order_photo_reader(p_user, p_order) is not null
$$;

-- ------------------------------------------------------------------ 5 · DYM+

-- Ce qu'une formule cliente aurait rendu sur ses `period_days` derniers jours : frais de
-- livraison des commandes livrées (si `delivery_refund`) et cashback en plus sur leur sous-total,
-- calculés comme le déclencheur `member_benefits_on_order` (0058).
create or replace function app.membership_estimate(p_user uuid, p_plan uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
  with plan as (
    select pl.period_days, pl.currency_code,
           coalesce((pl.benefits ->> 'delivery_refund')::boolean, false) as refund,
           coalesce((pl.benefits ->> 'cashback_bonus_bps')::int, 0) as bps
    from public.membership_plans pl where pl.id = p_plan and pl.audience = 'client'
  ),
  delivered as (
    select o.delivery_fee_minor, o.subtotal_minor, o.fulfillment
    from public.orders o
    join public.purchases pu on pu.id = o.purchase_id
    cross join plan
    where pu.user_id = p_user and o.status = 'delivered' and o.currency_code = plan.currency_code
      and o.delivered_at >= now() - make_interval(days => plan.period_days)
  )
  select jsonb_build_object(
    'days', plan.period_days,
    'order_count', (select count(*) from delivered),
    'delivery_count', (select count(*) from delivered where fulfillment = 'delivery'),
    'delivery_fees_minor', (select coalesce(sum(delivery_fee_minor), 0) from delivered),
    'value_minor',
      case when plan.refund then (select coalesce(sum(delivery_fee_minor), 0) from delivered) else 0 end
      + (select coalesce(sum(floor(subtotal_minor * plan.bps / 10000.0)), 0) from delivered)::bigint)
  from plan
$$;

-- Copie (0062) : estimation par formule.
create or replace function public.membership_offer(p_audience text) returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_user uuid := app.require_user();
  v_store public.stores;
  v_country char(2);
begin
  if p_audience = 'vendor' then
    select * into v_store from public.stores where id = app.own_store_id();
    v_country := v_store.country_code;
  elsif p_audience = 'client' then
    v_country := (select country_code from public.profiles where user_id = v_user);
  else
    raise exception 'invalid_audience' using errcode = '22023';
  end if;
  return jsonb_build_object(
    'currency_code', app.user_currency(v_user),
    'wallet_balance_minor', coalesce(app.ledger_balance(
      (select id from public.ledger_accounts where kind = 'user_wallet' and user_id = v_user
         and currency_code = app.user_currency(v_user))), 0),
    -- Formules vendeuse : payées d'abord depuis le solde de la boutique.
    'store_balance_minor', case when v_store.id is null then null else coalesce(app.ledger_balance(
      (select id from public.ledger_accounts where kind = 'store_balance' and store_id = v_store.id
         and currency_code = app.user_currency(v_user))), 0) end,
    'plans', coalesce((select jsonb_agg(jsonb_build_object(
        'id', pl.id, 'code', pl.code, 'name', pl.name, 'description', pl.description,
        'price_minor', pl.price_minor, 'currency_code', pl.currency_code, 'period_days', pl.period_days,
        'benefits', pl.benefits,
        -- Ce que la formule aurait rendu sur la dernière période (cliente seulement).
        'estimate', case when p_audience = 'client' then app.membership_estimate(v_user, pl.id) end,
        'active_until', (select max(m.ends_at) from public.memberships m where m.plan_id = pl.id
          and m.ends_at > now()
          and (case when p_audience = 'vendor' then m.store_id = v_store.id else m.user_id = v_user end)))
        order by pl.sort, pl.code)
      from public.membership_plans pl
      where pl.country_code = v_country and pl.audience = p_audience and pl.is_active), '[]'::jsonb));
end
$fn$;

-- ------------------------------------------------------------------ 6 · achats groupés

-- Copie (0057) : quartier de la boutique, pour savoir d'où vient l'offre.
create or replace function app.group_offer_json(p_offer uuid, p_user uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', o.id, 'store_id', o.store_id, 'store_name', s.name, 'store_zone_name', z.name,
    'product_id', o.product_id, 'product_name', p.name, 'variant_id', o.variant_id,
    'photo_key', (select f.object_key from public.product_photos f where f.product_id = p.id order by f.sort limit 1),
    'currency_code', o.currency_code, 'group_price_minor', o.group_price_minor,
    'price_minor', app.variant_price(o.variant_id), 'min_quantity', o.min_quantity,
    'member_delivery_fee_minor', o.member_delivery_fee_minor, 'closes_at', o.closes_at,
    'committed', coalesce((select sum(quantity) from public.group_members where offer_id = o.id), 0),
    'members', (select count(*) from public.group_members where offer_id = o.id),
    'my_quantity', (select quantity from public.group_members where offer_id = o.id and user_id = p_user),
    'ordered', exists (select 1 from public.group_members where offer_id = o.id and user_id = p_user
                       and order_id is not null),
    'reached', o.reached_at is not null,
    'status', case when o.status = 'cancelled' then 'cancelled'
                   when o.closes_at <= now() then 'closed' else 'open' end)
  from public.group_offers o
  join public.stores s on s.id = o.store_id
  left join public.zones z on z.id = s.zone_id
  join public.products p on p.id = o.product_id
  where o.id = p_offer
$$;

-- ------------------------------------------------------------------ droits

revoke all on function app.open_dispute(uuid, uuid, text, text, text[]),
  app.membership_estimate(uuid, uuid), app.order_photo_reader(uuid, uuid) from public;
