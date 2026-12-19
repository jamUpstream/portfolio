-- Run as postgres. Roles, notes and temporary guest sessions all roll back.
begin;

do $$
declare
  reader text;
  actor uuid;
  token uuid;
begin
  perform pg_advisory_xact_lock(738915,1);
  foreach reader in array array['anon','authenticated'] loop
    actor := gen_random_uuid();
    token := gen_random_uuid();
    insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
      values(actor,'QA '||actor,false,'{}',0,0,3,0,0,clock_timestamp());
    insert into studio_private.sessions(token_hash,player) values(sha256(uuid_send(token)),actor);
    perform set_config('studio.workshop_'||reader,token::text,true);
  end loop;
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.workshop_anon')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  guest public.studio_players;
  spot record;
begin
  guest := public.studio_sync(token,1003,-5.5,-4,0,0,outfit,p_dance=>4);
  if guest.room<>1003 or guest.x<>-5.5 or guest.z<>-4 or guest.dance<>4 or guest.look<>outfit then
    raise exception 'Workshop arrival failed';
  end if;
  guest := public.studio_sync(token,1003,5.5,4,0,0,outfit);
  if guest.x<>5.5 or guest.z<>4 or guest.dance<>0 then raise exception 'Workshop movement failed'; end if;

  for spot in select * from (values
    (1003,-5.501,0,0),(1003,5.501,0,0),(1003,0,-4.001,0),(1003,0,4.001,0),
    (1003,-3.75,2.3,-1),(1003,3.75,2.3,1),(1006,0,0,0)
  ) invalid(room,x,z,seat) loop
    begin
      perform public.studio_sync(token,spot.room,spot.x,spot.z,0,spot.seat,outfit);
      raise exception 'Invalid room, position or seat accepted %',spot;
    exception when invalid_parameter_value then
      if sqlerrm<>'Invalid studio position' then raise; end if;
    end;
  end loop;

  for spot in select * from (values
    (1002,0,-2),(1003,-2.501,-2),(1003,2.501,-2),(1003,0,-1.049),(1003,0,-3.101)
  ) invalid(room,x,z) loop
    -- Change dance state to bypass ordinary movement sample throttling.
    guest := public.studio_sync(token,spot.room,spot.x,spot.z,0,0,outfit,p_dance=>1-guest.dance);
    begin
      perform public.studio_pin(token,'QA',0,repeat('0',160));
      raise exception 'Posted too far from board %',spot;
    exception when insufficient_privilege then
      if sqlerrm<>'Stand near the workshop board' then raise; end if;
    end;
  end loop;
  perform public.studio_sync(token,1003,2.5,-1.05,0,0,outfit,p_dance=>3);
  perform set_config('studio.workshop_actor',guest.id::text,true);
end $$;
reset role;

do $$
declare
  reader text;
  expired uuid;
begin
  foreach reader in array array['anon','authenticated'] loop
    if not has_function_privilege(reader,'public.studio_pin(uuid,text,int,text)','EXECUTE')
      or not has_table_privilege(reader,'public.studio_workshop_notes','SELECT')
      or has_table_privilege(reader,'public.studio_workshop_notes','INSERT,UPDATE,DELETE,TRUNCATE')
      or has_table_privilege(reader,'studio_private.sessions','SELECT,INSERT,UPDATE,DELETE') then
      raise exception 'Incorrect workshop privileges for %', reader;
    end if;
  end loop;
  insert into public.studio_workshop_notes(name,body,paper,drawing,created_at)
    values('QA','expired',1,repeat('4',160),clock_timestamp()-interval '25 hours') returning id into expired;
  perform set_config('studio.workshop_expired',expired::text,true);
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.workshop_anon')::uuid;
  actor uuid := current_setting('studio.workshop_actor')::uuid;
  blank text := repeat('0',160);
  note public.studio_workshop_notes;
  bad record;
begin
  if exists (select from public.studio_workshop_notes where id=current_setting('studio.workshop_expired')::uuid)
    then raise exception 'Expired note visible'; end if;
  begin
    perform public.studio_pin(actor,'QA',0,blank);
    raise exception 'Public id accepted as token';
  exception when invalid_authorization_specification then null; end;
  for bad in select * from (values
    ('',1,blank),(E' \t\n ',0,blank),(repeat('x',101),1,blank),(null,1,blank),
    ('x',null,blank),('x',-1,blank),('x',4,blank),('x',1,null),('x',1,blank||'1'),
    ('x',1,left(blank,159)),('x',1,left(blank,159)||'5'),('x',1,left(blank,159)||'z')
  ) invalid(body,paper,drawing) loop
    begin
      perform public.studio_pin(token,bad.body,bad.paper,bad.drawing);
      raise exception 'Invalid note accepted %',bad;
    exception when invalid_parameter_value then null; end;
  end loop;
  note := public.studio_pin(token,'  '||repeat('x',100)||'  ',0,blank);
  if note.id is null or note.name<>'QA '||actor or note.body<>repeat('x',100) or note.paper<>0 or note.drawing<>blank
    then raise exception 'Text note mismatch'; end if;
  perform set_config('studio.workshop_note',note.id::text,true);
  begin
    perform public.studio_pin(token,'another',2,blank);
    raise exception 'Immediate duplicate allowed';
  exception when raise_exception then
    if sqlerrm<>'Wait 30 seconds between notes' then raise; end if;
  end;
end $$;

set local role authenticated;
do $$
declare
  token uuid := current_setting('studio.workshop_authenticated')::uuid;
  outfit jsonb := '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}';
  note public.studio_workshop_notes;
begin
  if not exists (select from public.studio_workshop_notes where id=current_setting('studio.workshop_note')::uuid)
     or exists (select from public.studio_workshop_notes where id=current_setting('studio.workshop_expired')::uuid)
    then raise exception 'Incorrect note visibility'; end if;
  perform public.studio_sync(token,1003,-2.5,-3.1,0,0,outfit);
  note := public.studio_pin(token,'',3,repeat('0124',40));
  if note.id is null or note.paper<>3 or note.body<>'' or note.drawing<>repeat('0124',40)
    then raise exception 'Drawing mismatch'; end if;
end $$;
reset role;

update studio_private.sessions set last_pin_at=clock_timestamp()-interval '31 seconds'
  where player=current_setting('studio.workshop_actor')::uuid;
update public.studio_players set updated_at=clock_timestamp()-interval '31 seconds'
  where id=(select player from studio_private.sessions where token_hash=sha256(uuid_send(current_setting('studio.workshop_authenticated')::uuid)));

set local role anon;
do $$
begin
  perform public.studio_pin(current_setting('studio.workshop_anon')::uuid,'after cooldown',2,repeat('0',160));
  begin
    perform public.studio_pin(current_setting('studio.workshop_authenticated')::uuid,'expired token',0,repeat('0',160));
    raise exception 'Stale player accepted';
  exception when invalid_authorization_specification then null; end;
  perform public.studio_leave(current_setting('studio.workshop_anon')::uuid);
  if not exists (select from public.studio_workshop_notes where id=current_setting('studio.workshop_note')::uuid)
    then raise exception 'Leaving removed note'; end if;
end $$;

rollback;
