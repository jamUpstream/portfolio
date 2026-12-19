begin;

-- Messages outlive their senders. The room roster may lose a player at any time.
create table public.studio_messages (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null,
  name text not null,
  owner boolean not null,
  body text not null check (char_length(body) between 1 and 200),
  created_at timestamptz not null,
  expires_at timestamptz not null check (expires_at = created_at + interval '24 hours')
);
create index studio_messages_feed on public.studio_messages(created_at desc,id desc);
create index studio_messages_sender on public.studio_messages(player_id,created_at desc);
create index studio_messages_expiry on public.studio_messages(expires_at);
alter table public.studio_messages enable row level security;
revoke all on public.studio_messages from public, anon, authenticated;
grant select on public.studio_messages to anon, authenticated;
create policy "Public for 24 hours" on public.studio_messages for select to anon, authenticated
  using (expires_at > statement_timestamp());
alter publication supabase_realtime add table public.studio_messages;

-- Keep retries private. A single deletion removes both the post and its receipt.
create table studio_private.chat_requests (
  player_id uuid not null,
  nonce uuid not null,
  message_id uuid unique not null references public.studio_messages(id) on delete cascade,
  primary key (player_id,nonce)
);
alter table studio_private.chat_requests enable row level security;
revoke all on studio_private.chat_requests from public, anon, authenticated;

create function studio_private.post_message(p_token uuid,p_nonce uuid,p_body text)
returns public.studio_messages
language plpgsql security definer set search_path='' as $$
declare
  actor public.studio_players;
  posted public.studio_messages;
  stamp timestamptz;
  clean text;
begin
  if p_nonce is null or p_body is null or octet_length(p_body)>4096 then
    raise invalid_parameter_value using message='Invalid chat message';
  end if;
  -- Trim the same whitespace as String.trim(), including nonbreaking spaces.
  clean := btrim(p_body,U&'\0009\000A\000B\000C\000D\0020\00A0\1680\2000\2001\2002\2003\2004\2005\2006\2007\2008\2009\200A\2028\2029\202F\205F\3000\FEFF');
  if char_length(clean) not between 1 and 200 then
    raise invalid_parameter_value using message='Use 1 to 200 characters';
  end if;

  -- Serialize simultaneous sends for this player only, including a retried request.
  -- Identity comes exclusively from the current Studio session.
  select p.* into actor from studio_private.sessions s
    join public.studio_players p on p.id=s.player
    where s.token_hash=sha256(uuid_send(p_token)) for update of p;
  stamp := clock_timestamp();
  if actor.id is null or actor.updated_at<=stamp-interval '30 seconds' then
    raise invalid_authorization_specification using message='Active studio session required';
  end if;

  select m.* into posted from studio_private.chat_requests r
    join public.studio_messages m on m.id=r.message_id
    where r.player_id=actor.id and r.nonce=p_nonce;
  if found then
    if posted.expires_at<=stamp or posted.body<>clean then
      raise invalid_parameter_value using message='Invalid chat retry';
    end if;
    return posted;
  end if;
  if exists (select from public.studio_messages
             where player_id=actor.id and created_at>stamp-interval '2 seconds') then
    raise exception using errcode='P0001',message='Wait two seconds between messages';
  end if;

  insert into public.studio_messages(player_id,name,owner,body,created_at,expires_at)
    values(actor.id,actor.name,actor.owner,clean,stamp,stamp+interval '24 hours')
    returning * into posted;
  insert into studio_private.chat_requests(player_id,nonce,message_id)
    values(actor.id,p_nonce,posted.id);
  return posted;
end $$;

create function public.studio_post(p_token uuid,p_nonce uuid,p_body text)
returns public.studio_messages
language sql security invoker set search_path='' as $$
  select studio_private.post_message(p_token,p_nonce,p_body)
$$;

create function public.studio_chat_time() returns timestamptz
language sql volatile security invoker set search_path='' as $$select clock_timestamp()$$;

revoke execute on function studio_private.post_message, public.studio_post, public.studio_chat_time
  from public, anon, authenticated;
grant execute on function studio_private.post_message, public.studio_post, public.studio_chat_time
  to anon, authenticated;

-- The policy hides expired messages immediately, even if this job starts late.
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('studio-chat-expiry','* * * * *',
  'delete from public.studio_messages where expires_at <= statement_timestamp()');

commit;
