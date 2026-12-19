-- Run as postgres. Restore the previous track, clock, private clip and sessions on rollback.
begin;

do $$
declare
  actor uuid := gen_random_uuid();
  token uuid := gen_random_uuid();
begin
  perform from public.studio_music where singleton for update;
  update studio_private.dj_clip set audio=null,uploaded_at=null;
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values (actor,'QA '||actor,false,'{}',1000,0,-2,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values (sha256(uuid_send(token)),actor);
  perform set_config('studio.playlist_token',token::text,true);
end $$;

set local role anon;
do $$
declare
  dj uuid := current_setting('studio.playlist_token')::uuid;
  state public.studio_music;
  choice text;
  prior integer;
  started timestamptz;
  -- Three seconds of synthetic MPEG-1 Layer III frames.
  clip text := encode(decode(repeat('fffb9400'||repeat('00',380),125),'hex'),'base64');
begin
  select revision into strict prior from public.studio_music where singleton;
  state := public.studio_dj(dj,prior,'upload',clip,3);
  begin
    perform public.studio_dj(dj,prior,'house');
    raise exception 'Stale revision replaced the upload';
  exception when serialization_failure then null; end;
  begin
    perform public.studio_dj(gen_random_uuid(),state.revision,'island');
    raise exception 'Unknown visitor reached the deck';
  exception when insufficient_privilege then null; end;
  begin
    perform public.studio_dj(dj,state.revision,'arcade',clip,3);
    raise exception 'Built-in song accepted an upload';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.studio_dj(dj,state.revision,'unknown');
    raise exception 'Unlisted song accepted';
  exception when invalid_parameter_value then null; end;
  foreach choice in array array['house','island','arcade','studio','party'] loop
    prior := state.revision;
    started := clock_timestamp();
    state := public.studio_dj(dj,prior,choice);
    if state.track is distinct from choice or state.revision<>prior+1
       or state.started_at<started or state.duration is not null
       or public.studio_audio(dj,state.revision) is not null then
      raise exception 'Incorrect playback clock or audio for %',choice;
    end if;
  end loop;
end $$;
reset role;

do $$
begin
  if not exists (select from studio_private.dj_clip where audio is null and uploaded_at is not null) then
    raise exception 'Playing a built-in song must clear the clip and retain the upload cooldown';
  end if;
end $$;

rollback;
