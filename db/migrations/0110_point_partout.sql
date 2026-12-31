-- 0110 — Le point exact partout (spec 120). Composer, recettes, listes, vidéos, stories, achats
-- groupés et suggestions suivent le point choisi, comme l'Accueil (0108). Position facultative :
-- sans elle, le quartier sert comme avant, donc les apps déjà installées continuent de marcher.

-- Proximité entre 0 et 1 : 1 sur place, 0,5 à 1 km, 0,2 à 4 km. Sans point (ou boutique sans
-- position) : 1 dans le même quartier, sinon 0, comme avant.
create or replace function app.store_closeness(p_store uuid, p_zone uuid, p_lat numeric, p_lng numeric)
returns numeric
language sql stable security definer set search_path = ''
as $$
  select coalesce(
    (select 1 / (1 + app.distance_m(sp.lat, sp.lng, p_lat, p_lng) / 1000.0)
     from app.store_point(p_store) sp
     where p_lat is not null and p_lng is not null and sp.lat is not null),
    (select (s.zone_id = p_zone)::int from public.stores s where s.id = p_store),
    0)::numeric
$$;
revoke all on function app.store_closeness(uuid, uuid, numeric, numeric) from public;

drop function app.copilot_pick(uuid, jsonb, integer);
CREATE OR REPLACE FUNCTION app.copilot_pick(p_zone uuid, p_needs jsonb, p_max integer DEFAULT 7, p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_need jsonb;
  v_query tsquery;
  v_country char(2) := app.zone_country(p_zone);
  w public.ranking_rules := app.ranking_weights(v_country);
  v_stores uuid[] := '{}';
  v_items jsonb := '[]'::jsonb;
  v_missing jsonb := '[]'::jsonb;
  v_pick record;
  v_label text;
begin
  for v_need in select n from jsonb_array_elements(coalesce(p_needs, '[]'::jsonb)) n
                limit least(greatest(coalesce(p_max, 7), 1), 20) loop
    v_label := left(trim(coalesce(v_need ->> 'label', v_need ->> 'query', '')), 60);
    v_query := app.expand_query(v_need ->> 'query', v_country);
    v_pick := null;
    if v_query is not null then
      with cand as (
        select p.id as product_id, s.id as store_id,
               ts_rank(p.search, v_query) as text_rank,
               (s.id = any(v_stores)) as same_store,
               app.store_open_at(s.id, now()) as open_now,
               coalesce((app.store_rating(s.id) ->> 'rating')::numeric, 0) / 5 as rating,
               app.product_min_price(p.id) as price,
               app.store_closeness(s.id, p_zone, p_latitude, p_longitude) as closeness
        from public.products p
        join public.stores s on s.id = p.store_id
        where p.status = 'published' and s.status = 'active'
          and p.search @@ v_query
          and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
          and app.product_available(p.id)
      ),
      norm as (
        select c.*,
               c.text_rank / nullif(max(c.text_rank) over (), 0) as text_n,
               case when max(c.price) over () = min(c.price) over () then 1
                    else 1 - (c.price - min(c.price) over ())::numeric
                         / (max(c.price) over () - min(c.price) over ()) end as price_n
        from cand c
      ),
      scored as (
        select n.*,
               w.weight_text * coalesce(n.text_n, 0) as s_text,
               w.weight_same_store * n.same_store::int as s_store,
               w.weight_open * n.open_now::int as s_open,
               w.weight_rating * n.rating as s_rating,
               w.weight_price * n.price_n as s_price,
               w.weight_same_zone * n.closeness as s_zone
        from norm n
      )
      select s.product_id, s.store_id,
             (select v.id from public.product_variants v
              where v.product_id = s.product_id and coalesce(v.stock_quantity, 1) > 0
              order by app.variant_price(v.id), v.sort limit 1) as variant_id,
             (select r.code from (values
                ('same_store', s.s_store), ('open_now', s.s_open), ('top_rated', s.s_rating),
                ('best_price', s.s_price), ('nearby', s.s_zone), ('best_match', s.s_text)
              ) as r (code, v) order by r.v desc, r.code limit 1) as reason
      into v_pick
      from scored s
      order by s.s_text + s.s_store + s.s_open + s.s_rating + s.s_price + s.s_zone desc,
               s.price, s.product_id
      limit 1;
    end if;
    if v_pick.variant_id is null then
      if length(v_label) > 0 then
        v_missing := v_missing || to_jsonb(v_label);
      end if;
    else
      v_stores := array_append(v_stores, v_pick.store_id);
      v_items := v_items || jsonb_build_object('variant_id', v_pick.variant_id,
        'quantity', coalesce((v_need ->> 'quantity')::int, 1), 'need', v_label,
        'reason', v_pick.reason);
    end if;
  end loop;
  return app.copilot_quote(v_items) || jsonb_build_object('missing', v_missing);
end
$function$;
revoke all on function app.copilot_pick(uuid, jsonb, integer, numeric, numeric) from public;

drop function public.recipe_basket(uuid, uuid, integer);
CREATE OR REPLACE FUNCTION public.recipe_basket(p_content uuid, p_zone uuid DEFAULT NULL::uuid, p_servings integer DEFAULT NULL::integer, p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := app.current_user_id();
  v_content public.contents;
  v_zone uuid;
  v_servings int;
  v_needs jsonb;
  v_pick jsonb;
  v_items jsonb := '[]'::jsonb;
  v_out jsonb;
begin
  select * into v_content from public.contents where id = p_content;
  if v_content.id is null or not app.content_visible(v_content, now()) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  v_servings := coalesce(p_servings, v_content.servings);
  if v_servings < 1 or v_servings > 50 then
    raise exception 'invalid_servings' using errcode = '22023';
  end if;
  v_zone := coalesce(p_zone, (select zone_id from public.profiles where user_id = v_user));
  -- Produits tagués encore en vente et livrables ici (toujours 1).
  select coalesce(jsonb_agg(jsonb_build_object('variant_id', v.id, 'quantity', 1, 'need', p.name,
           'reason', 'tagged') order by cp.sort), '[]'::jsonb)
  into v_items
  from public.content_products cp
  join public.products p on p.id = cp.product_id and p.status = 'published'
  join public.stores s on s.id = p.store_id and s.status = 'active'
  join lateral (select pv.id from public.product_variants pv
                where pv.product_id = p.id and coalesce(pv.stock_quantity, 1) > 0
                order by app.variant_price(pv.id), pv.sort limit 1) v on true
  where cp.content_id = p_content and app.store_serves_here(s.id, v_zone, p_latitude, p_longitude) and app.product_available(p.id);
  -- Ingrédients mis à l'échelle des portions demandées.
  select coalesce(jsonb_agg(i || jsonb_build_object('quantity',
           greatest(1, ceil(coalesce((i ->> 'quantity')::numeric, 1) * v_servings / v_content.servings))::int)
         order by o), '[]'::jsonb)
  into v_needs
  from jsonb_array_elements(v_content.ingredients) with ordinality as t(i, o);
  v_pick := app.copilot_pick(v_zone, v_needs, 15, p_latitude, p_longitude);
  select v_items || coalesce(jsonb_agg(jsonb_build_object('variant_id', i ->> 'variant_id',
           'quantity', (i ->> 'quantity')::int, 'need', i ->> 'need', 'reason', i ->> 'reason')), '[]'::jsonb)
  into v_items
  from jsonb_array_elements(coalesce(v_pick -> 'stores', '[]'::jsonb)) st,
       jsonb_array_elements(st -> 'items') i
  where not exists (select 1 from jsonb_array_elements(v_items) t where t ->> 'variant_id' = i ->> 'variant_id');
  v_out := app.copilot_quote(v_items) || jsonb_build_object(
    'missing', coalesce(v_pick -> 'missing', '[]'::jsonb),
    'servings', v_servings, 'base_servings', v_content.servings);
  perform app.emit_event('recipe_basket_built', v_user, 'client', 'server',
    (select country_code from public.profiles where user_id = v_user), 'content', p_content::text,
    jsonb_build_object('items_count', coalesce((v_out ->> 'item_count')::int, 0),
      'missing_count', jsonb_array_length(coalesce(v_out -> 'missing', '[]'::jsonb)),
      'servings', v_servings));
  return v_out;
end
$function$;
revoke all on function public.recipe_basket(uuid, uuid, integer, numeric, numeric) from public;
grant execute on function public.recipe_basket(uuid, uuid, integer, numeric, numeric) to authenticated;

drop function public.shopping_list_proposal(uuid, uuid);
CREATE OR REPLACE FUNCTION public.shopping_list_proposal(p_id uuid, p_zone uuid DEFAULT NULL::uuid, p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := app.current_user_id();
  v_list public.shopping_lists;
  v_zone uuid;
  v_out jsonb;
begin
  select * into v_list from public.shopping_lists where id = p_id and user_id = v_user;
  if v_list.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  v_zone := coalesce(p_zone, v_list.zone_id, (select zone_id from public.profiles where user_id = v_user));
  v_out := app.copilot_pick(v_zone, v_list.items, 20, p_latitude, p_longitude);
  perform app.emit_event('shopping_list_proposed', v_user, 'client', 'server',
    (select country_code from public.profiles where user_id = v_user), 'shopping_list', v_list.id::text,
    jsonb_build_object('items_count', coalesce((v_out ->> 'item_count')::int, 0),
      'stores_count', jsonb_array_length(coalesce(v_out -> 'stores', '[]'::jsonb)),
      'missing_count', jsonb_array_length(coalesce(v_out -> 'missing', '[]'::jsonb))));
  return v_out || jsonb_build_object('list_id', v_list.id, 'list_name', v_list.name);
end
$function$;
revoke all on function public.shopping_list_proposal(uuid, uuid, numeric, numeric) from public;
grant execute on function public.shopping_list_proposal(uuid, uuid, numeric, numeric) to authenticated;

drop function public.content_feed(uuid, text, timestamptz, integer, uuid, timestamptz);
CREATE OR REPLACE FUNCTION public.content_feed(p_zone uuid DEFAULT NULL::uuid, p_tab text DEFAULT 'for_you'::text, p_before timestamp with time zone DEFAULT NULL::timestamp with time zone, p_limit integer DEFAULT 10, p_product uuid DEFAULT NULL::uuid, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := app.current_user_id();
begin
  if p_tab not in ('for_you', 'following') then
    raise exception 'onglet inconnu' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(app.content_json(c.id, v_user) order by c.created_at desc)
    from (
      select c.id, c.created_at from public.contents c
      where app.content_visible(c, p_at)
        and c.kind in ('video', 'post')
        and (c.store_id is null or app.store_serves_here(c.store_id, p_zone, p_latitude, p_longitude))
        and (c.author_id is null or p_zone is null or exists (
          select 1 from public.creator_profiles cr join public.zones z on z.id = p_zone
          join public.cities ci on ci.id = z.city_id
          where cr.user_id = c.author_id and cr.country_code = ci.country_code))
        and (p_before is null or c.created_at < p_before)
        and (p_product is null or exists (select 1 from public.content_products cp
                                          where cp.content_id = c.id and cp.product_id = p_product))
        and (p_tab = 'for_you' or (c.store_id is not null and exists (
          select 1 from public.orders o join public.purchases pu on pu.id = o.purchase_id
          where o.store_id = c.store_id and pu.user_id = v_user)))
      order by c.created_at desc
      limit greatest(1, least(coalesce(p_limit, 10), 20))) c), '[]'::jsonb);
end
$function$;
revoke all on function public.content_feed(uuid, text, timestamptz, integer, uuid, timestamptz, numeric, numeric) from public;
grant execute on function public.content_feed(uuid, text, timestamptz, integer, uuid, timestamptz, numeric, numeric) to anonymous, authenticated;

drop function public.content_feed_ranked(uuid, text, text, integer, integer, timestamptz);
CREATE OR REPLACE FUNCTION public.content_feed_ranked(p_zone uuid DEFAULT NULL::uuid, p_tab text DEFAULT 'for_you'::text, p_category text DEFAULT NULL::text, p_offset integer DEFAULT 0, p_limit integer DEFAULT 10, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := app.current_user_id();
  v_country char(2) := coalesce(app.zone_country(p_zone),
    (select country_code from public.profiles where user_id = app.current_user_id()));
  w public.feed_ranking_rules := app.feed_weights(v_country);
begin
  -- Spec 101 : « Près de moi », contenus des boutiques qui livrent ici, par date.
  if p_tab not in ('for_you', 'following', 'near') then
    raise exception 'onglet inconnu' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(app.content_json(x.id, v_user) || app.content_feed_extra(x.id, v_user)
                     order by case when p_tab in ('following', 'near') then 0 else x.score end desc, x.created_at desc, x.id)
    from (select y.* from (
      select c.id, c.created_at,
             w.weight_recency * (1.0 / (1 + extract(epoch from (p_at - c.created_at)) / 86400.0))
           + w.weight_engagement * least(1.0,
               ((select count(*) from public.content_likes l where l.content_id = c.id)
                + 2 * (select count(*) from public.content_comments k
                       where k.content_id = c.id and k.status = 'published')
                + c.click_count
                -- Spec 103 : vidéos regardées jusqu'au bout.
                + 2 * c.completion_count)::numeric / (c.view_count + 10))
           + w.weight_followed * app.follows_content(v_user, c)::int
           + w.weight_local * case when c.store_id is null then 0
                                 else app.store_closeness(c.store_id, p_zone, p_latitude, p_longitude) end
           + w.weight_affinity * least(1.0, (
               select count(*) from public.content_likes l join public.contents o on o.id = l.content_id
               where l.user_id = v_user and o.category_id is not null and o.category_id = c.category_id
                 and l.created_at > p_at - interval '60 days')::numeric / 5)
           + w.weight_shoppable * exists (select 1 from public.content_products cp where cp.content_id = c.id)::int
             as score
      from public.contents c
      where app.content_visible(c, p_at)
        and c.kind in ('video', 'post')
        and (c.store_id is null or app.store_serves_here(c.store_id, p_zone, p_latitude, p_longitude))
        and (c.author_id is null or v_country is null or exists (
          select 1 from public.creator_profiles cr where cr.user_id = c.author_id and cr.country_code = v_country))
        and (p_category is null or exists (
          select 1 from public.content_categories cc where cc.id = c.category_id and cc.slug = p_category))
        and (p_tab <> 'following' or app.follows_content(v_user, c))
        and (p_tab <> 'near' or c.store_id is not null)) y
      -- Abonnements : par date ; « pour toi » : par score.
      order by case when p_tab in ('following', 'near') then 0 else y.score end desc, y.created_at desc, y.id
      offset greatest(coalesce(p_offset, 0), 0)
      limit greatest(1, least(coalesce(p_limit, 10), 20))) x), '[]'::jsonb);
end
$function$;
revoke all on function public.content_feed_ranked(uuid, text, text, integer, integer, timestamptz, numeric, numeric) from public;
grant execute on function public.content_feed_ranked(uuid, text, text, integer, integer, timestamptz, numeric, numeric) to anonymous, authenticated;

drop function public.content_stories(uuid, timestamptz);
CREATE OR REPLACE FUNCTION public.content_stories(p_zone uuid DEFAULT NULL::uuid, p_at timestamp with time zone DEFAULT now(), p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'store', jsonb_build_object('id', s.id, 'name', s.name, 'cover_key', (select f.object_key from public.products p
                                join public.product_photos f on f.product_id = p.id
                                where p.store_id = s.id and p.status = 'published'
                                order by p.published_at, f.sort limit 1)),
           'stories', stories) order by latest desc), '[]'::jsonb)
  from (
    select c.store_id, max(c.created_at) as latest,
           jsonb_agg(app.content_json(c.id, app.current_user_id()) order by c.created_at) as stories
    from public.contents c
    where c.kind = 'story' and app.content_visible(c, p_at) and app.store_serves_here(c.store_id, p_zone, p_latitude, p_longitude)
    group by c.store_id) g
  join public.stores s on s.id = g.store_id
$function$;
revoke all on function public.content_stories(uuid, timestamptz, numeric, numeric) from public;
grant execute on function public.content_stories(uuid, timestamptz, numeric, numeric) to anonymous, authenticated;

drop function public.group_offers_near(uuid);
CREATE OR REPLACE FUNCTION public.group_offers_near(p_zone uuid DEFAULT NULL::uuid, p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (
    select app.require_user() as id,
           coalesce(p_zone, (select zone_id from public.profiles where user_id = app.current_user_id())) as zone
  )
  select coalesce(jsonb_agg(app.group_offer_json(o.id, (select id from me)) order by o.closes_at), '[]'::jsonb)
  from public.group_offers o join public.stores s on s.id = o.store_id
  where s.status = 'active' and o.status = 'open'
    and ((o.closes_at > now() and app.store_serves_here(s.id, (select zone from me), p_latitude, p_longitude))
         or (app.group_active(o) and exists (select 1 from public.group_members m
                                              where m.offer_id = o.id and m.user_id = (select id from me))))
$function$;
revoke all on function public.group_offers_near(uuid, numeric, numeric) from public;
grant execute on function public.group_offers_near(uuid, numeric, numeric) to authenticated;

drop function public.search_suggestions(text, uuid);
CREATE OR REPLACE FUNCTION public.search_suggestions(p_prefix text, p_zone uuid DEFAULT NULL::uuid, p_latitude numeric DEFAULT NULL::numeric, p_longitude numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_prefix text := lower(left(trim(coalesce(p_prefix, '')), 40));
  v_like text;
begin
  if length(v_prefix) < 1 then
    return '[]'::jsonb;
  end if;
  v_like := replace(replace(replace(v_prefix, '\', '\\'), '%', '\%'), '_', '\_');
  return coalesce((
    select jsonb_agg(jsonb_build_object('kind', kind, 'label', label, 'category_id', category_id)
                     order by ord, lower(label ->> 'fr'))
    from (
      select * from (
        select distinct on (c.id) 'category' as kind, c.label, c.id as category_id, 0 as ord
        from public.categories c
        where c.is_active
          and exists (select 1 from jsonb_each_text(c.label) l
                      where lower(l.value) like v_like || '%' or lower(l.value) like '% ' || v_like || '%')
        limit 3) cats
      union all
      select * from (
        select distinct on (lower(p.name)) 'product' as kind, jsonb_build_object('fr', p.name),
               null::uuid, 1
        from public.products p
        join public.stores s on s.id = p.store_id
        where p.status = 'published' and s.status = 'active'
          and app.store_serves_here(s.id, p_zone, p_latitude, p_longitude)
          and (lower(p.name) like v_like || '%' or lower(p.name) like '% ' || v_like || '%')
        order by lower(p.name)
        limit 5) prods
    ) t), '[]'::jsonb);
end
$function$;
revoke all on function public.search_suggestions(text, uuid, numeric, numeric) from public;
grant execute on function public.search_suggestions(text, uuid, numeric, numeric) to anonymous, authenticated;
