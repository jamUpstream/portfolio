-- Run as postgres with James offline. All changes, including the temporary
-- isolation of other guests' private flags, are rolled back. No real player
-- or existing message is modified. Run before enabling automated messages.
begin;
do $$
declare
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  ta uuid := gen_random_uuid();
  tb uuid := gen_random_uuid();
  reader text;
begin
  perform pg_advisory_xact_lock(738915,1);
  if exists(select from public.studio_players where owner and updated_at>clock_timestamp()-interval '30 seconds') then
    raise exception 'Run guide preference checks while James is offline';
  end if;
  foreach reader in array array['anon','authenticated'] loop
    if has_table_privilege(reader,'studio_private.sessions','SELECT,UPDATE,DELETE,INSERT')
      or has_table_privilege(reader,'public.studio_messages','UPDATE,DELETE,INSERT')
      or has_function_privilege(reader,'studio_private.advance_guide(uuid[],timestamptz)','EXECUTE')
      or not has_function_privilege(reader,'public.studio_guide_pause(uuid,boolean)','EXECUTE')
      or not has_function_privilege(reader,'public.studio_guide_say(uuid)','EXECUTE') then
      raise exception 'Incorrect studio permissions for %',reader;
    end if;
  end loop;
  update studio_private.sessions set guide_paused=true where not guide_paused;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    select id,'QA '||id,false,'{}',0,0,0,0,0,clock_timestamp() from unnest(array[a,b]) id;
  insert into studio_private.sessions(token_hash,player) values
    (sha256(uuid_send(ta)),a),(sha256(uuid_send(tb)),b);
  perform set_config('studio.test_a',a::text,true);
  perform set_config('studio.test_b',b::text,true);
  perform set_config('studio.test_ta',ta::text,true);
  perform set_config('studio.test_tb',tb::text,true);
  perform set_config('studio.test_start',clock_timestamp()::text,true);
  perform studio_private.advance_guide(array[a],clock_timestamp());
end $$;

set local role anon;
do $$
declare
  a uuid := current_setting('studio.test_a')::uuid;
  b uuid := current_setting('studio.test_b')::uuid;
  ta uuid := current_setting('studio.test_ta')::uuid;
  tb uuid := current_setting('studio.test_tb')::uuid;
  state jsonb;
begin
  perform set_config('request.headers','{"origin":"http://localhost:4188"}',true);
  begin
    perform public.studio_guide_say(ta);
    raise exception 'Preview origin accepted';
  exception when insufficient_privilege then null; end;
  perform set_config('request.headers','{"origin":"https://jam-ownstudio.vercel.app"}',true);
  begin
    perform public.studio_guide_pause(b,true);
    raise exception 'Public player ID accepted as token';
  exception when invalid_authorization_specification then null; end;
  state := public.studio_guide(ta);
  if not (state @> jsonb_build_object('target',a,'paused',false,'roaming',false))
     or coalesce((state->>'remaining_ms')::int,0) not between 1 and 15000
     or jsonb_typeof(state->'look') is distinct from 'object' then
    raise exception 'Wrong initial turn %',state;
  end if;
  state := public.studio_guide_pause(ta,true);
  if not (state @> jsonb_build_object('target',b,'paused',true,'roaming',false,'remaining_ms',null))
    or (public.studio_guide(tb)->>'paused')::boolean is distinct from false
    or (public.studio_guide(ta)->>'paused')::boolean is distinct from true
    or public.studio_guide_say(ta) is distinct from false then
    raise exception 'Pause did not isolate one guest %',state;
  end if;
  state := public.studio_guide_pause(tb,true);
  if not (state @> '{"target":null,"remaining_ms":null,"paused":true,"roaming":true}')
     or coalesce((state->>'roam_ms')::bigint,0) not between
        floor(extract(epoch from current_setting('studio.test_start')::timestamptz)*1000)
        and floor(extract(epoch from clock_timestamp())*1000) then
    raise exception 'All guests paused, expected shared roaming %',state;
  end if;
  if (public.studio_guide_pause(ta,false)->>'target')::uuid is distinct from a then
    raise exception 'Guest did not resume';
  end if;
  if exists(select from public.studio_messages where player_id='00000000-0000-4000-8000-000000000001'
      and created_at>=current_setting('studio.test_start')::timestamptz) then
    raise exception 'Guide read or pause posted a message';
  end if;
  if public.studio_guide_say(ta) is distinct from true then raise exception 'Guide stayed silent'; end if;
end $$;

set local role authenticated;
do $$
declare
  tb uuid := current_setting('studio.test_tb')::uuid;
begin
  perform public.studio_guide_pause(tb,false);
  if public.studio_guide_say(tb) is distinct from false then raise exception 'Cooldown was per visitor'; end if;
end $$;
reset role;

do $$
declare
  a uuid := current_setting('studio.test_a')::uuid;
  b uuid := current_setting('studio.test_b')::uuid;
  ta uuid := current_setting('studio.test_ta')::uuid;
  tb uuid := current_setting('studio.test_tb')::uuid;
  sender constant uuid := '00000000-0000-4000-8000-000000000001';
  started timestamptz := current_setting('studio.test_start')::timestamptz;
  first_post public.studio_messages;
  state jsonb;
begin
  select * into strict first_post from public.studio_messages where player_id=sender and created_at>=started;
  if first_post.owner or first_post.name<>'James’s guide'
    or first_post.expires_at-first_post.created_at<>interval '24 hours' then
    raise exception 'Incorrect sender or expiration';
  end if;
  update public.studio_messages set created_at=created_at-interval '5 minutes',
    expires_at=expires_at-interval '5 minutes' where id=first_post.id;
  -- A stale owner row can retain the unique owner slot until presence cleanup.
  if not exists(select from public.studio_players where owner) then
    update public.studio_players set owner=true where id=b;
    state := public.studio_guide(ta);
    if not (state @> '{"target":null,"remaining_ms":null,"roaming":false}')
        or public.studio_guide_say(ta) is distinct from false then
      raise exception 'Live owner did not retire guide %',state;
    end if;
    update public.studio_players set owner=false where id=b;
  end if;
  if public.studio_guide_say(tb) is distinct from true then raise exception 'Cooldown did not expire'; end if;
  if not exists(select from public.studio_messages where player_id=sender and created_at>=started
      and body<>first_post.body) then raise exception 'Guide line did not rotate'; end if;
  update public.studio_players set updated_at=clock_timestamp()-interval '31 seconds' where id=a;
  begin
    perform public.studio_guide_say(ta);
    raise exception 'Stale session allowed to post';
  exception when invalid_authorization_specification then null; end;
  begin
    perform public.studio_guide_pause(ta,true);
    raise exception 'Stale session allowed to pause';
  exception when invalid_authorization_specification then null; end;
  perform public.studio_guide_pause(tb,true);
  perform public.studio_leave(tb);
  if exists(select from studio_private.sessions where player=b) then raise exception 'Pause survived leave'; end if;
end $$;
rollback;
