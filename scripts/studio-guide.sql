-- Run as postgres. No new actor, turn or session survives the rollback.
begin;
do $$
declare
  token uuid := gen_random_uuid();
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  c uuid := gen_random_uuid();
  stamp timestamptz := clock_timestamp();
  turn studio_private.guide_turn;
  deadline timestamptz;
  previous uuid;
  result jsonb;
begin
  -- Use the same advisory lock as the roster. Never change real player rows.
  perform pg_advisory_xact_lock(738915,1);
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    select id,'QA '||id,false,'{}',0,0,0,0,0,stamp from unnest(array[a,b,c]) id;
  insert into studio_private.sessions(token_hash,player) values
    (sha256(uuid_send(token)),a),(sha256(uuid_send(gen_random_uuid())),b),
    (sha256(uuid_send(gen_random_uuid())),c);
  perform set_config('studio.test_token',token::text,true);
  perform set_config('studio.test_actor',a::text,true);

  -- Isolate the choice of target from anyone visiting during the test.
  perform studio_private.advance_guide('{}',stamp);
  if exists (select from studio_private.guide_turn) then raise exception 'Empty roster retained a turn'; end if;
  turn := studio_private.advance_guide(array[a],stamp);
  if turn.target is distinct from a or turn.deadline is not null then raise exception 'Solo turn'; end if;
  turn := studio_private.advance_guide(array[a,b],stamp);
  deadline := stamp+interval '15 seconds';
  if turn.target is distinct from a or turn.deadline is distinct from deadline then
    raise exception 'Solo to multi timer';
  end if;
  turn := studio_private.advance_guide(array[c,b,a],deadline-interval '1 millisecond');
  if turn.target is distinct from a or turn.deadline is distinct from deadline then
    raise exception 'Late join interrupted a turn';
  end if;
  for i in 1..12 loop
    previous := turn.target;
    turn := studio_private.advance_guide(array[a,b,c],deadline);
    if turn.target is null or turn.target=previous or turn.target not in (a,b,c)
       or turn.deadline is distinct from deadline+interval '15 seconds' then
      raise exception 'Expired turn repeated or had wrong duration';
    end if;
    deadline := turn.deadline;
  end loop;
  previous := turn.target;
  turn := studio_private.advance_guide(array_remove(array[a,b,c],previous),deadline-interval '10 seconds');
  if turn.target is null or turn.target=previous or turn.deadline is distinct from deadline+interval '5 seconds' then
    raise exception 'Missing target not immediately replaced';
  end if;
  turn := studio_private.advance_guide(array[a],deadline);
  if turn.target is distinct from a or turn.deadline is not null then raise exception 'Timer continued solo'; end if;
  perform studio_private.advance_guide(null,deadline);
  if exists (select from studio_private.guide_turn) then raise exception 'Owner did not retire guide'; end if;

  -- Keep existing visitors intact. Test the public owner branch even on an empty server.
  if not exists(select from public.studio_players where owner) then
    update public.studio_players set owner=true where id=c;
  end if;
  result := public.studio_guide(token);
  if exists(select from public.studio_players where owner and updated_at>clock_timestamp()-interval '30 seconds')
      and (result->>'target' is not null or result->>'remaining_ms' is not null) then
    raise exception 'Guide appeared with live owner';
  end if;
  delete from public.studio_players where id=c;
  if has_table_privilege('anon','studio_private.guide_turn','SELECT,INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','studio_private.guide_turn','SELECT,INSERT,UPDATE,DELETE')
    or has_function_privilege('anon','studio_private.advance_guide(uuid[],timestamptz)','EXECUTE')
    or has_function_privilege('authenticated','studio_private.advance_guide(uuid[],timestamptz)','EXECUTE') then
    raise exception 'Private guide grants exposed';
  end if;
end $$;

set local role anon;
do $$
declare
  result jsonb;
begin
  begin
    perform public.studio_guide(current_setting('studio.test_actor')::uuid);
    raise exception 'Public player id accepted as a token';
  exception when invalid_authorization_specification then null; end;
  result := public.studio_guide(current_setting('studio.test_token')::uuid);
  if jsonb_typeof(result->'look') is distinct from 'object' or
     result->'look' is distinct from coalesce((select studio_avatar from public.site_settings where id=1),result->'look') then
    raise exception 'Saved outfit mismatch';
  end if;
  if not exists(select from public.studio_players where owner) and
     (not exists(select from public.studio_players where id=(result->>'target')::uuid and not owner)
      or coalesce((result->>'remaining_ms')::int,0) not between 1 and 15000) then
    raise exception 'Active guests did not share a timed turn';
  end if;
  perform set_config('studio.test_response',result::text,true);
end $$;
set local role authenticated;
do $$
begin
  if (public.studio_guide(current_setting('studio.test_token')::uuid)->>'target')
      is distinct from (current_setting('studio.test_response')::jsonb->>'target') then
    raise exception 'Different clients saw different targets';
  end if;
end $$;
reset role;
do $$
declare
  actor uuid := current_setting('studio.test_actor')::uuid;
begin
  perform studio_private.advance_guide(array[actor],clock_timestamp());
  update public.studio_players set updated_at=clock_timestamp()-interval '31 seconds' where id=actor;
  begin
    perform public.studio_guide(current_setting('studio.test_token')::uuid);
    raise exception 'Expired session accepted';
  exception when invalid_authorization_specification then null; end;
  perform public.studio_leave(current_setting('studio.test_token')::uuid);
  if exists(select from studio_private.guide_turn) then raise exception 'Orphaned guide turn'; end if;
end $$;
rollback;
