-- Spec 122 : le Composer, les recettes et les listes prennent d'abord une boutique ouverte. Une boutique
-- fermée pouvait l'emporter par sa note ou son prix, et le panier composé ne se commandait pas. Elle
-- n'est proposée que si aucune boutique ouverte ne vend ce qu'il faut.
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
      order by s.open_now desc, s.s_text + s.s_store + s.s_open + s.s_rating + s.s_price + s.s_zone desc,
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
