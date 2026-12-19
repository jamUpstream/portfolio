-- Rehearse as postgres. The isolated DJ, listener, clip and clock all roll back.
begin;

do $$
declare
  actor uuid;
  token uuid;
  who text;
  reader text;
begin
  perform from public.studio_music where singleton for update;
  if not found or not exists (select from pg_publication_tables where pubname='supabase_realtime'
     and schemaname='public' and tablename='studio_music')
     or not exists (select from cron.job where jobname='studio-dj-expiry' and active and schedule='* * * * *') then
    raise exception 'Missing DJ clock, publication or cleanup';
  end if;
  foreach reader in array array['anon','authenticated'] loop
    if not has_table_privilege(reader,'public.studio_music','SELECT')
       or has_table_privilege(reader,'public.studio_music','INSERT,UPDATE,DELETE,TRUNCATE')
       or has_table_privilege(reader,'studio_private.dj_clip','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
       or has_function_privilege(reader,'studio_private.expire_music()','EXECUTE')
       or has_function_privilege(reader,'studio_private.check_mp3(text,numeric)','EXECUTE')
       or not has_function_privilege(reader,'public.studio_dj(uuid,int,text,text,numeric)','EXECUTE')
       or not has_function_privilege(reader,'public.studio_audio(uuid,int)','EXECUTE') then
      raise exception 'Incorrect DJ privileges for %',reader;
    end if;
  end loop;
  update studio_private.dj_clip set audio=null,uploaded_at=null;
  update public.studio_music set revision=10,track='party',duration=null;
  foreach who in array array['dj','listener','outside','stale'] loop
    actor := gen_random_uuid();
    token := gen_random_uuid();
    insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
      values (actor,'QA '||actor,false,'{}',case when who='outside' then 0 else 1000 end,
        case when who='listener' then 2.31 else 2.3 end,-1.15,0,0,
        clock_timestamp()-case when who='stale' then interval '31 seconds' else interval '0 seconds' end);
    insert into studio_private.sessions(token_hash,player) values (sha256(uuid_send(token)),actor);
    perform set_config('studio.test_'||who,token::text,true);
    if who='listener' then perform set_config('studio.listener_id',actor::text,true); end if;
  end loop;
end $$;

set local role anon;
do $$
declare
  dj uuid := current_setting('studio.test_dj')::uuid;
  listener uuid := current_setting('studio.test_listener')::uuid;
  state public.studio_music;
  token uuid;
  bad record;
  -- 125 MPEG-1 Layer III frames at 48 kHz, 128 kbps, exactly three seconds.
  frame text := 'fffb9400'||repeat('00',380);
  mp3 bytea := decode(repeat(frame,125),'hex');
  encoded text := replace(encode(mp3,'base64'),E'\n','');
  tagged text := encode(decode('494433040000000000027878','hex')||mp3||'TAG'::bytea||decode(repeat('00',125),'hex'),'base64');
begin
  foreach token in array array[gen_random_uuid(),null::uuid,current_setting('studio.test_outside')::uuid,
                             current_setting('studio.test_stale')::uuid] loop
    begin
      perform public.studio_dj(token,10,'studio');
      raise exception 'Invalid DJ accepted';
    exception when insufficient_privilege then null; end;
    begin
      perform public.studio_audio(token,10);
      raise exception 'Invalid listener accepted';
    exception when insufficient_privilege then null; end;
  end loop;
  begin
    perform public.studio_dj(listener,10,'studio');
    raise exception 'Deck reached from across room';
  exception when insufficient_privilege then null; end;
  for bad in select * from (values
    ('other',null,null),('studio',encoded,null),('party',null,1),('upload',null,1),
    ('upload',encoded,0),('upload',encoded,361),('upload',encoded,15),
    ('upload','invalid!',3),('upload',encode('not an MP3'::bytea,'base64'),3),
    ('upload',encode(decode('49443304000000000000','hex'),'base64'),3),
    ('upload',encode(substring(mp3 from 1 for 47999),'base64'),3),
    ('upload',encode(set_byte(mp3,384,0),'base64'),3)
  ) as invalid(track,audio,duration) loop
    begin
      perform public.studio_dj(dj,10,bad.track,bad.audio,bad.duration);
      raise exception 'Invalid DJ input accepted';
    exception when invalid_parameter_value or invalid_text_representation then null; end;
  end loop;
  begin
    -- Same encoded length as a 5 MiB upload, one byte over when decoded.
    perform public.studio_dj(dj,10,'upload',repeat('A',6990508),3);
    raise exception 'Oversize clip accepted';
  exception when invalid_parameter_value then null; end;
  state := public.studio_dj(dj,10,'studio');
  if state.track<>'studio' or state.duration is not null or state.revision<>11 then
    raise exception 'Built-in track did not start';
  end if;
  state := public.studio_dj(dj,11,'upload',tagged,3);
  if state.revision<>12 or state.track<>'upload' or state.duration<>3
      or public.studio_audio(listener,12) is distinct from encoded
      or public.studio_audio(listener,11) is not null then
    raise exception 'Private MP3 round trip failed';
  end if;
  begin
    perform public.studio_dj(dj,11,'party');
    raise exception 'Old revision cleared the current upload';
  exception when serialization_failure then null; end;
  perform set_config('studio.test_clip',encoded,true);
end $$;
reset role;

-- Move the listener up to the booth. Any active visitor there can remove a clip.
update public.studio_players set x=0,z=-2 where id=current_setting('studio.listener_id')::uuid;
set local role authenticated;
do $$
declare
  token uuid := current_setting('studio.test_listener')::uuid;
begin
  perform public.studio_dj(token,12,'party');
  begin
    perform public.studio_dj(token,13,'upload',current_setting('studio.test_clip'),3);
    raise exception 'Reset bypassed shared upload cooldown';
  exception when sqlstate 'PT429' then null; end;
end $$;
reset role;
do $$
begin
  if exists (select from studio_private.dj_clip where audio is not null)
      or not exists (select from public.studio_music where revision=13 and track='party') then
    raise exception 'Reset did not remove the clip';
  end if;
  update studio_private.dj_clip set uploaded_at=clock_timestamp()-interval '16 seconds';
  perform public.studio_dj(current_setting('studio.test_dj')::uuid,13,'upload',current_setting('studio.test_clip'),3);
  perform studio_private.expire_music();
  if not exists (select from studio_private.dj_clip where audio is not null) then
    raise exception 'Cleanup removed a playing clip';
  end if;
  update public.studio_music set started_at=clock_timestamp()-interval '4 seconds';
  if public.studio_audio(current_setting('studio.test_listener')::uuid,14) is not null then
    raise exception 'Expired MP3 accessible before cleanup';
  end if;
  perform studio_private.expire_music();
  perform studio_private.expire_music();
  if not exists (select from public.studio_music where revision=15 and track='party' and duration is null)
      or exists (select from studio_private.dj_clip where audio is not null) then
    raise exception 'Expired Party Room upload survived cleanup';
  end if;
end $$;

rollback;
