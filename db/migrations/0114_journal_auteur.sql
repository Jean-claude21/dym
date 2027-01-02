-- Spec 122 : le journal nomme toujours l'auteur du geste. Un membre de l'équipe sans prénom y
-- apparaissait comme « — » ; il est désigné par son e-mail.
create or replace function public.admin_audit(
  p_query text default null,
  p_action text default null,
  p_entity_type text default null,
  p_from timestamptz default null,
  p_to timestamptz default null,
  p_limit int default 50,
  p_offset int default 0
) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_q text := nullif(trim(p_query), '');
  v_like text;
begin
  perform app.require_admin();
  v_like := '%' || replace(replace(replace(coalesce(v_q, ''), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  return (
    with hits as (
      select a.* from public.audit_log a
      where (p_action is null or a.action = p_action)
        and (p_entity_type is null or a.entity_type = p_entity_type)
        and (p_from is null or a.occurred_at >= p_from)
        and (p_to is null or a.occurred_at < p_to)
        and (v_q is null or a.action ilike v_like or a.entity_id ilike v_like
             or a.reason ilike v_like or a.entity_type ilike v_like))
    select jsonb_build_object(
      'total', (select count(*) from hits),
      'entries', (select coalesce(jsonb_agg(jsonb_build_object(
                    'id', h.id, 'occurred_at', h.occurred_at, 'actor_id', h.actor_id,
                    'actor_first_name', coalesce(
                      (select nullif(trim(first_name), '') from public.profiles where user_id = h.actor_id),
                      (select u.email from neon_auth."user" u where u.id = h.actor_id)),
                    'action', h.action, 'entity_type', h.entity_type, 'entity_id', h.entity_id,
                    'before', h.before, 'after', h.after, 'reason', h.reason)
                    order by h.occurred_at desc, h.id desc), '[]'::jsonb)
                  from (select * from hits order by occurred_at desc, id desc
                        limit least(greatest(coalesce(p_limit, 50), 1), 200)
                        offset greatest(coalesce(p_offset, 0), 0)) h),
      'actions', (select coalesce(jsonb_agg(distinct action), '[]'::jsonb) from public.audit_log),
      'entity_types', (select coalesce(jsonb_agg(distinct entity_type), '[]'::jsonb) from public.audit_log)));
end
$$;
