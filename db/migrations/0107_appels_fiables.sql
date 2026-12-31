-- 0107 — Appels fiables (spec 118) : nom de l'appelant dans la notification, refus depuis la
-- notification sans session (jeton de l'appel), arrêt de la sonnerie, appel resté ouvert clos au
-- lieu de bloquer le suivant, vidéo ouverte.

update public.feature_flags set is_enabled = true where key = 'calls_video' and country_code is null;

-- Jeton remis à la seule personne appelée, dans sa notification ; vaut pour cet appel, tant qu'il sonne.
alter table public.calls add column decline_token uuid not null default gen_random_uuid();

create or replace function app.call_caller_name(p_call uuid) returns text
language sql stable security definer set search_path = ''
as $$
  select coalesce(case when c.caller_role = 'vendor' then s.name
                       else (select first_name from public.profiles where user_id = c.caller_id) end, 'DYM')
  from public.calls c
  join public.conversations cv on cv.id = c.conversation_id
  join public.stores s on s.id = cv.store_id
  where c.id = p_call
$$;

create or replace function public.start_call(p_conversation uuid, p_kind text) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_user uuid := app.require_user();
  v_role text := app.conversation_role(v_user, p_conversation);
  v_country char(2) := (select country_code from public.profiles where user_id = v_user);
  v_real boolean;
  v_id uuid;
  v_token uuid;
  v_open uuid;
begin
  if v_role is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_kind not in ('audio', 'video') then raise exception 'invalid_kind' using errcode = '22023'; end if;
  if p_kind = 'video' and not app.feature_enabled('calls_video', v_country) then
    raise exception 'video_disabled' using errcode = 'P0001';
  end if;
  v_real := app.feature_enabled('calls_livekit', v_country);
  if not v_real and not app.feature_enabled('calls_simulated', v_country) then
    raise exception 'feature_disabled' using errcode = 'P0001';
  end if;
  perform app.close_stale_calls(p_conversation);
  -- Qui rappelle dans cette conversation n'est plus dans l'appel précédent (app tuée, réseau
  -- perdu) : on le clôt. Sa durée réelle est inconnue : aucune durée n'est inventée.
  update public.calls set status = 'ended', ended_at = answered_at
  where conversation_id = p_conversation and status = 'ongoing'
  returning id into v_open;
  if v_open is not null then perform app.call_summary(v_open); end if;
  if exists (select 1 from public.calls where conversation_id = p_conversation and status = 'ringing') then
    raise exception 'call_in_progress' using errcode = '22023';
  end if;
  insert into public.calls (conversation_id, caller_role, caller_id, kind, provider)
  values (p_conversation, v_role, v_user, p_kind, case when v_real then 'livekit' else 'simulated' end)
  returning id, decline_token into v_id, v_token;
  perform app.notify(app.conversation_peer(p_conversation, v_role),
    case when v_role = 'client' then 'incoming_call_vendor' else 'incoming_call' end, 'messages', null, null,
    jsonb_build_object('conversation_id', p_conversation, 'call_id', v_id, 'kind', p_kind,
      'caller_name', app.call_caller_name(v_id), 'decline_token', v_token));
  perform app.emit_event('call_started', v_user, v_role, 'server', v_country, 'call', v_id::text,
    jsonb_build_object('kind', p_kind, 'provider', case when v_real then 'livekit' else 'simulated' end));
  return app.call_json(v_id, v_user);
end
$fn$;

-- État de l'appel et téléphones de la personne appelée, pour la Function : elle fait taire la
-- sonnerie dès que l'appel ne sonne plus. Réservé aux deux personnes de la conversation.
create or replace function app.call_signal(p_user uuid, p_call uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_call public.calls;
  v_kind text;
begin
  select * into v_call from public.calls where id = p_call;
  if v_call.id is null or app.conversation_role(p_user, v_call.conversation_id) is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  v_kind := case when v_call.caller_role = 'client' then 'incoming_call_vendor' else 'incoming_call' end;
  return jsonb_build_object(
    'status', app.call_effective_status(v_call),
    'tokens', coalesce((select jsonb_agg(t.token) from public.push_tokens t
      where t.user_id = app.conversation_peer(v_call.conversation_id, v_call.caller_role)
        and t.app = app.notification_app(v_kind)), '[]'::jsonb));
end
$fn$;

-- « Refuser » depuis la notification, app fermée : le jeton reçu avec l'appel tient lieu de droit.
-- Faux : jeton inconnu ou appel qui ne sonne plus.
create or replace function app.decline_call(p_call uuid, p_token uuid) returns boolean
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_call public.calls;
begin
  select * into v_call from public.calls where id = p_call and decline_token = p_token for update;
  if v_call.id is null or app.call_effective_status(v_call) <> 'ringing' then return false; end if;
  update public.calls set status = 'declined', ended_at = clock_timestamp() where id = p_call;
  perform app.call_summary(p_call);
  return true;
end
$fn$;

-- Appel manqué : même nom que pendant la sonnerie (la boutique quand la vendeuse appelle).
create or replace function app.notify_missed_call()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_callee uuid := app.conversation_peer(new.conversation_id, new.caller_role);
begin
  if new.status = 'missed' and old.status = 'ringing' and v_callee is not null then
    perform app.notify(v_callee,
      case when new.caller_role = 'client' then 'call_missed_vendor' else 'call_missed' end,
      'messages', null, null,
      jsonb_build_object('conversation_id', new.conversation_id, 'call_id', new.id, 'kind', new.kind,
        'caller_name', app.call_caller_name(new.id)));
    perform app.emit_event('call_missed', new.caller_id, new.caller_role, 'server', null, 'call', new.id::text,
      jsonb_build_object('kind', new.kind));
  end if;
  return new;
end
$$;

update public.notification_templates set title = '{caller_name}', body = 'Appel DYM entrant'
where kind in ('incoming_call', 'incoming_call_vendor') and locale = 'fr';
update public.notification_templates set title = '{caller_name}', body = 'Incoming DYM call'
where kind in ('incoming_call', 'incoming_call_vendor') and locale = 'en';

revoke all on function app.call_caller_name(uuid), app.call_signal(uuid, uuid),
  app.decline_call(uuid, uuid) from public;
