-- Run as postgres. No message or actor survives this transaction.
begin;

do $$
declare
  token uuid := gen_random_uuid();
  actor uuid := gen_random_uuid();
begin
  -- Keep the test independent of real guests, seats and the live owner.
  insert into public.studio_players(id,name,owner,look,room,x,z,yaw,seat,updated_at)
    values (actor,'QA '||actor,false,'{}',0,0,0,0,0,clock_timestamp());
  insert into studio_private.sessions(token_hash,player) values (sha256(uuid_send(token)),actor);
  perform set_config('studio.test_token',token::text,true);
  perform set_config('studio.test_actor',actor::text,true);
  if not exists (select from pg_publication_tables where pubname='supabase_realtime'
      and schemaname='public' and tablename='studio_messages') then
    raise exception 'Missing Realtime publication';
  end if;
end $$;

set local role anon;
do $$
declare
  token uuid := current_setting('studio.test_token')::uuid;
  actor uuid := current_setting('studio.test_actor')::uuid;
  nonce uuid := gen_random_uuid();
  message public.studio_messages;
begin
  if public.studio_chat_time() is null then raise exception 'Missing chat clock'; end if;
  begin
    perform public.studio_post(actor,nonce,'public player id');
    raise exception 'Public player ID allowed to post';
  exception when invalid_authorization_specification then null; end;
  begin
    perform public.studio_post(token,nonce,E'  \t\n ');
    raise exception 'Blank post accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.studio_post(token,nonce,repeat(chr(128578),201));
    raise exception 'Long post accepted';
  exception when invalid_parameter_value then null; end;
  begin
    perform 1 from studio_private.chat_requests;
    raise exception 'Nonce history exposed';
  exception when insufficient_privilege then null; end;

  message := public.studio_post(token,nonce,E' \t'||repeat(chr(128578),200)||E'\n ');
  if message.player_id<>actor or message.name<>'QA '||actor or message.owner
     or message.body<>repeat(chr(128578),200)
     or message.expires_at-message.created_at<>interval '24 hours' then
    raise exception 'Message identity, trim or expiry mismatch';
  end if;
  perform set_config('studio.test_first',message.id::text,true);
  if (public.studio_post(token,nonce,message.body)).id<>message.id then
    raise exception 'Retry created a duplicate';
  end if;
  begin
    perform public.studio_post(token,nonce,'changed');
    raise exception 'Nonce reused for different text';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.studio_post(token,gen_random_uuid(),'too fast');
    raise exception using errcode='XX000',message='No send cooldown';
  exception when sqlstate 'P0001' then null; end;
end $$;

reset role;
update public.studio_messages set created_at=created_at-interval '3 minutes',
  expires_at=expires_at-interval '3 minutes' where id=current_setting('studio.test_first')::uuid;

set local role authenticated;
do $$
declare
  token uuid := current_setting('studio.test_token')::uuid;
  message public.studio_messages;
begin
  message := public.studio_post(token,gen_random_uuid(),'<b>plain text</b>');
  perform set_config('studio.test_second',message.id::text,true);
  if message.body<>'<b>plain text</b>' then raise exception 'Plain text altered'; end if;
  if has_table_privilege('authenticated','public.studio_messages','INSERT,UPDATE,DELETE')
    or has_table_privilege('anon','public.studio_messages','INSERT,UPDATE,DELETE') then
    raise exception 'Direct write grants found';
  end if;
end $$;

reset role;
update public.studio_players set updated_at=now()-interval '31 seconds'
  where id=current_setting('studio.test_actor')::uuid;
set local role anon;
do $$
begin
  begin
    perform public.studio_post(current_setting('studio.test_token')::uuid,gen_random_uuid(),'stale');
    raise exception 'Inactive guest can send';
  exception when invalid_authorization_specification then null; end;
end $$;
reset role;
delete from public.studio_players where id=current_setting('studio.test_actor')::uuid;

-- Move both posts through the same 24-hour window, three minutes apart.
update public.studio_messages set
  created_at=now()-interval '24 hours'+case when id=current_setting('studio.test_first')::uuid
    then interval '0 minutes' else interval '3 minutes' end,
  expires_at=now()+case when id=current_setting('studio.test_first')::uuid
    then interval '0 minutes' else interval '3 minutes' end
  where player_id=current_setting('studio.test_actor')::uuid;

set local role anon;
do $$
begin
  if exists(select from public.studio_messages where id=current_setting('studio.test_first')::uuid)
    or not exists(select from public.studio_messages where id=current_setting('studio.test_second')::uuid) then
    raise exception 'Expiry or retention after leaving failed';
  end if;
end $$;

reset role;
do $$
declare
  first_id uuid := current_setting('studio.test_first')::uuid;
  second_id uuid := current_setting('studio.test_second')::uuid;
  cleanup text;
begin
  if not exists(select from public.studio_messages where id=first_id) then
    raise exception 'Expired test row missing before cleanup';
  end if;
  select command into cleanup from cron.job where jobname='studio-chat-expiry'
    and schedule='* * * * *' and active and username=current_user;
  if cleanup is distinct from 'delete from public.studio_messages where expires_at <= statement_timestamp()' then
    raise exception 'Missing or unexpected expiry job';
  end if;
  execute cleanup;
  if exists(select from public.studio_messages where id=first_id)
    or exists(select from studio_private.chat_requests where message_id=first_id)
    or not exists(select from public.studio_messages where id=second_id) then
    raise exception 'Expiry cleanup mismatch';
  end if;
end $$;
rollback;
