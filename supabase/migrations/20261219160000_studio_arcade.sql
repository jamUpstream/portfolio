begin;

alter table public.studio_players add column arcade integer not null default 0 check (arcade between 0 and 3);
-- Keep the association private. Each game gets a different random score ID,
-- and the link to the player is destroyed on departure with the session.
alter table studio_private.sessions
  add column arcade_started_at timestamptz,
  add column arcade_ids uuid[] not null default '{}',
  add column arcade_bests integer[] not null default '{}';

create table public.studio_arcade_scores (
  id uuid primary key default gen_random_uuid(),
  game integer not null check (game between 1 and 3),
  name text not null,
  score integer not null check (score>0),
  achieved_at timestamptz not null
);
alter table public.studio_arcade_scores enable row level security;
revoke all on public.studio_arcade_scores from public, anon, authenticated;
grant select on public.studio_arcade_scores to anon, authenticated;
create policy "Read arcade rankings" on public.studio_arcade_scores
  for select to anon, authenticated using (true);

create function studio_private.near_cabinet(game int,room int,x float8,z float8)
returns boolean language sql immutable strict set search_path='' as $$
  select room=1004 and abs(x::numeric-(game-2)*3.4)<=1.5 and z between -2.25 and -.15
$$;
revoke execute on function studio_private.near_cabinet from public, anon, authenticated;

create or replace function studio_private.sync_player(
  p_token uuid, p_room int, p_x float8, p_z float8, p_yaw float8, p_seat int,
  p_look jsonb, p_ticket uuid, p_join boolean, p_dance integer default 0
) returns public.studio_players
language plpgsql security definer set search_path='' as $$
declare
  actor public.studio_players;
  party constant boolean := p_room=1000;
  court constant boolean := p_room=1001;
  cafe constant boolean := p_room=1002;
  x_limit constant float8 := case when party or court then 8.5 else 5.5 end;
  seat_limit constant int := case when court or p_room in (1003,1004) then 0 when cafe then 2 when party then 4 else 1 end;
  seat_x numeric;
  admin_id uuid;
  digest bytea := sha256(uuid_send(p_token));
  stamp timestamptz;
  outfit jsonb := p_look;
  choices constant jsonb := '{"hair":3,"hat":3,"top":3,"glasses":2,"bag":2,"skin":6,"hairColor":6,"hatColor":8,"shirt":8,"pants":8,"shoes":8}';
  names constant text[] := array[
    'Cache Me Outside','Pixel Pickle','Ctrl Alt Delight','Byte Buddy',
    'CSS Capybara','Kernel Pop','Figma Fig','Noodle Loop',
    'Boolean Bean','Doodle Bug','WiFi Waffle','Mango Merge',
    'Toast Malone','Tab Hoarder','Button Mushroom','Pixel Pusit',
    'Adobo Debugger','Pancit Panic','Halo Halo World','Buko Buffer',
    'Git Happens','Null Potato','Tiny Tarsier','Coffee Commit'
  ];
begin
  if p_dance is null or p_dance not between 0 and 8 then
    raise invalid_parameter_value using message='Invalid studio dance';
  end if;
  if p_token is null or p_join is null or p_room is null or p_room not between 0 and 1004
     or p_seat is null or p_seat not between -seat_limit and seat_limit
     or p_x is null or p_x not between -x_limit and x_limit
     or p_z is null or not (
       p_z between -4 and 4
       or (p_room=0 and p_z>4 and p_z<=7.15
           and abs(p_x)<=case when p_z<5.05 then .90 else 2.85 end)
     )
     or p_yaw is null or p_yaw not between -1000000 and 1000000
     or (p_seat<>0 and (p_room=0 or p_z not between 1.85 and 3.45)) then
    raise invalid_parameter_value using message='Invalid studio position';
  end if;

  if p_seat<>0 then
    seat_x := case when party then sign(p_seat::numeric)*(1.7+1.8*(abs(p_seat)-1))
                   when cafe then sign(p_seat::numeric)*(case abs(p_seat) when 1 then 1.6 else 3.8 end)
                   else 3.75*p_seat end;
    -- Compare decimal coordinates so each reach boundary is inclusive on both sides.
    if abs(p_x::numeric-seat_x) > (case when cafe then .90 when party then .95 else 1.25 end) then
      raise invalid_parameter_value using message='Invalid studio position';
    end if;
  end if;

  -- The roster is small. Serialize allocation, departure and bench changes,
  -- including two clients that request the last spot in the same instant.
  perform pg_advisory_xact_lock(738915,1);
  stamp := clock_timestamp();
  delete from studio_private.tickets where expires_at<=stamp;
  delete from public.studio_players p where p.updated_at<=stamp-interval '2 minutes'
    or not exists (select from studio_private.sessions s where s.player=p.id);
  update public.studio_players set seat=0 where seat<>0 and updated_at<=stamp-interval '30 seconds';

  select p.* into actor from public.studio_players p
    join studio_private.sessions s on p.id=s.player where s.token_hash=digest;
  if p_ticket is not null then
    if not p_join or actor.id is not null then
      raise insufficient_privilege using message='Owner handoff requires a new session';
    end if;
    delete from studio_private.tickets where ticket=p_ticket and expires_at>stamp
      returning administrator into admin_id;
    if admin_id is null then raise insufficient_privilege using message='Invalid or expired owner ticket'; end if;
    delete from public.studio_players where owner;
    actor.owner := true;
    actor.name := 'James Tercenio';
  elsif actor.id is null then
    if not p_join then raise invalid_authorization_specification using message='Studio session not found'; end if;
    actor.owner := false;
    select candidate into actor.name from unnest(names) candidate
      where not exists (select from public.studio_players p where p.name=candidate)
      order by random() limit 1;
    if actor.name is null then
      -- Prefer an active guest over a disconnected guest's reserved nickname.
      delete from public.studio_players where id=(
        select p.id from public.studio_players p where not p.owner and p.updated_at<=stamp-interval '30 seconds'
        order by p.updated_at limit 1
      ) returning name into actor.name;
      if actor.name is null then raise too_many_connections using message='Studio full'; end if;
    end if;
  -- A move or stop may arrive before the next ordinary position sample.
  elsif actor.room=p_room and actor.seat=p_seat
    and actor.dance=(case when p_seat=0 then p_dance else 0 end)
    and (actor.arcade=0 or studio_private.near_cabinet(actor.arcade,p_room,p_x,p_z))
    and actor.updated_at>stamp-interval '65 milliseconds' then
    return actor;
  end if;

  if actor.owner then
    outfit := coalesce((select studio_avatar from public.site_settings where id=1),
      '{"hair":0,"hat":1,"top":0,"glasses":0,"bag":1,"skin":2,"hairColor":0,"hatColor":0,"shirt":1,"pants":2,"shoes":1}'::jsonb);
  end if;
  if jsonb_typeof(outfit) is distinct from 'object' or octet_length(outfit::text)>256 then
    raise invalid_parameter_value using message='Invalid studio outfit';
  end if;
  if outfit - array(select jsonb_object_keys(choices)) <> '{}'::jsonb or exists (
    select from jsonb_each_text(choices) c
    where jsonb_typeof(outfit->c.key) is distinct from 'number'
      or not (outfit->>c.key ~ '^[0-9]$') or outfit->>c.key >= c.value
  ) then raise invalid_parameter_value using message='Invalid studio outfit'; end if;

  if p_seat<>0 then
    if exists (select from public.studio_players p where p.room=p_room and p.seat=p_seat
        and p.id is distinct from actor.id) then
      p_seat := 0;
      p_z := least(p_z,2.77);
    else
      p_dance := 0;
      p_x := seat_x;
      p_z := 3.4;
      p_yaw := 0;
    end if;
  end if;
  if actor.id is null then
    insert into public.studio_players(name,owner,look,room,x,z,yaw,seat,dance,updated_at)
      values(actor.name,actor.owner,outfit,p_room,p_x,p_z,p_yaw,p_seat,p_dance,stamp) returning * into actor;
    insert into studio_private.sessions(token_hash,player,administrator) values(digest,actor.id,admin_id);
  else
    update public.studio_players set look=outfit,room=p_room,x=p_x,z=p_z,yaw=p_yaw,seat=p_seat,dance=p_dance,
      arcade=case when actor.arcade<>0 and actor.updated_at>stamp-interval '30 seconds'
                   and studio_private.near_cabinet(actor.arcade,p_room,p_x,p_z)
                  then actor.arcade else 0 end,
      updated_at=stamp where id=actor.id returning * into actor;
  end if;
  return actor;
end $$;

-- null score starts a round, game 0 abandons it. Only a completed round
-- can improve a ranking. Client-side gameplay permits plausibility checks only.
create function studio_private.play_arcade(p_token uuid,p_game int,p_score int)
returns integer language plpgsql security definer set search_path='' as $$
declare
  actor public.studio_players;
  stamp timestamptz;
  started timestamptz;
  elapsed numeric;
  entry_id uuid;
  best integer;
begin
  if p_game is null or p_game not between 0 and 3 or p_score<0 or (p_game=0 and p_score is not null) then
    raise invalid_parameter_value using message='Invalid arcade request';
  end if;

  -- Serialize each visitor's starts and finishes with movement and departure.
  select p.* into actor from studio_private.sessions s
    join public.studio_players p on p.id=s.player
    where s.token_hash=sha256(uuid_send(p_token)) for update of p;
  stamp := clock_timestamp();
  if actor.id is null or actor.updated_at<=stamp-interval '30 seconds' then
    raise invalid_authorization_specification using message='Active studio session required';
  end if;
  if p_game=0 then
    update public.studio_players set arcade=0 where id=actor.id and arcade<>0;
    return 0;
  end if;
  if not studio_private.near_cabinet(p_game,actor.room,actor.x,actor.z) then
    raise insufficient_privilege using message='Stand near the arcade cabinet';
  end if;
  select arcade_started_at,arcade_ids[p_game],coalesce(arcade_bests[p_game],0)
    into started,entry_id,best from studio_private.sessions where player=actor.id;
  if p_score is null then
    if started>stamp-interval '500 milliseconds' then
      raise exception 'Wait before restarting';
    end if;
    update studio_private.sessions set arcade_started_at=stamp where player=actor.id;
    update public.studio_players set arcade=p_game,dance=0 where id=actor.id;
    return 0;
  end if;
  if actor.arcade<>p_game or started is null then
    raise insufficient_privilege using message='Start this arcade game first';
  end if;
  -- Allow two seconds for transport and rendering jitter. Match awards a
  -- hundred per pair and ten per remaining second only on a full board.
  elapsed := extract(epoch from stamp-started);
  if (p_game=1 and p_score>10*(elapsed+2))
     or (p_game=2 and p_score*.15>elapsed+2)
     or (p_game=3 and (p_score>1200 or p_score%10<>0 or (p_score<600 and p_score%100<>0))) then
    raise invalid_parameter_value using message='Invalid arcade score';
  end if;
  update public.studio_players set arcade=0 where id=actor.id;
  if p_score<=best then return best; end if;

  -- Lock only the affected game's tiny leaderboard while replacing and trimming.
  perform pg_advisory_xact_lock(738916,p_game);
  entry_id := coalesce(entry_id,gen_random_uuid());
  update studio_private.sessions set arcade_ids[p_game]=entry_id,arcade_bests[p_game]=p_score
    where player=actor.id;
  insert into public.studio_arcade_scores(id,game,name,score,achieved_at)
    values(entry_id,p_game,actor.name,p_score,stamp)
    on conflict(id) do update set score=excluded.score,achieved_at=excluded.achieved_at;
  delete from public.studio_arcade_scores where id in (
    select id from public.studio_arcade_scores where game=p_game
      order by score desc,achieved_at,id offset 20
  );
  return p_score;
end $$;

create function public.studio_arcade(p_token uuid,p_game int,p_score int)
returns integer language sql security invoker set search_path='' as $$
  select studio_private.play_arcade(p_token,p_game,p_score)
$$;
revoke execute on function studio_private.play_arcade, public.studio_arcade from public, anon, authenticated;
grant execute on function studio_private.play_arcade, public.studio_arcade to anon, authenticated;

notify pgrst, 'reload schema';
commit;
