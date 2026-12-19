begin;

-- Only the small playback clock goes through Realtime.
create table public.studio_music (
  singleton boolean primary key default true check (singleton),
  revision integer not null default 0 check (revision>=0),
  track text not null default 'party' check (track in ('party','studio','upload')),
  started_at timestamptz not null default clock_timestamp(),
  duration numeric(6,3),
  check (case when track='upload' then duration is not null and duration>0 and duration<=360
              else duration is null end)
);
insert into public.studio_music default values;
alter table public.studio_music enable row level security;
revoke all on public.studio_music from public, anon, authenticated;
grant select on public.studio_music to anon, authenticated;
create policy "Public party clock" on public.studio_music for select to anon, authenticated using (true);
alter publication supabase_realtime add table public.studio_music;

-- Clearing the clip leaves just a timestamp, so switching to a built-in
-- track cannot bypass the shared upload cooldown.
create table studio_private.dj_clip (
  singleton boolean primary key default true check (singleton),
  uploaded_at timestamptz,
  audio bytea check (octet_length(audio) between 1 and 5242880)
);
insert into studio_private.dj_clip default values;
alter table studio_private.dj_clip enable row level security;
revoke all on studio_private.dj_clip from public, anon, authenticated;

create function studio_private.require_party(p_token uuid, at_deck boolean)
returns void language plpgsql security invoker set search_path='' as $$
begin
  if not exists (
    select from studio_private.sessions s join public.studio_players p on p.id=s.player
    where s.token_hash=sha256(uuid_send(p_token)) and p.room=1000
      and p.updated_at>clock_timestamp()-interval '30 seconds'
      and (not at_deck or (abs(p.x)<=2.3 and p.z<=-1.15))
  ) then
    raise insufficient_privilege using message='Active Party Room session required at this location';
  end if;
end $$;

-- Recognize complete MPEG-1, 2 or 2.5 Layer III frames (including VBR).
-- Skip leading ID3v2 and trailing ID3v1 so metadata and cover art stay out.
create function studio_private.check_mp3(encoded text, seconds numeric)
returns bytea language plpgsql security invoker set search_path='' as $$
declare
  data bytea;
  pos int := 0;
  first_frame int;
  stop int;
  tag_size int := 0;
  version int;
  header int;
  hz int;
  rate int;
  sample_index int;
  samples int;
  frames int := 0;
  kbps int;
  mpeg1 constant int[] := array[32,40,48,56,64,80,96,112,128,160,192,224,256,320];
  mpeg2 constant int[] := array[8,16,24,32,40,48,56,64,80,96,112,128,144,160];
begin
  if encoded is null or octet_length(encoded)>6990508 or seconds is null or seconds<=0 or seconds>360 then
    raise invalid_parameter_value using message='MP3 required, up to 5 MiB and 360 seconds';
  end if;
  data := decode(encoded,'base64');
  stop := octet_length(data);
  if stop not between 10 and 5242880 then
    raise invalid_parameter_value using message='Invalid MP3 length';
  end if;
  if substring(data from 1 for 3)='ID3'::bytea then
    if get_byte(data,3) not between 2 and 4 then
      raise invalid_parameter_value using message='Invalid ID3 version';
    end if;
    for i in 6..9 loop
      if get_byte(data,i)>=128 then raise invalid_parameter_value using message='Invalid ID3 length'; end if;
      tag_size := tag_size*128+get_byte(data,i);
    end loop;
    pos := 10+tag_size;
    if get_byte(data,3)=4 and (get_byte(data,5)&16)<>0 then pos := pos+10; end if;
  end if;
  if stop>=128 and substring(data from stop-127 for 3)='TAG'::bytea then stop := stop-128; end if;
  first_frame := pos;
  while pos+4<=stop loop
    header := get_byte(data,pos+1)&254;
    rate := get_byte(data,pos+2);
    if get_byte(data,pos)<>255 or header not in (250,242,226) or (rate&12)=12
        or rate>>4 not between 1 and 14 or (version is not null and (version<>header or sample_index<>(rate&12))) then
      raise invalid_parameter_value using message='Invalid MP3 frame';
    end if;
    if hz is null then
      version := header;
      sample_index := rate&12;
      samples := case when version=250 then 1152 else 576 end;
      hz := (array[44100,48000,32000])[1+(sample_index>>2)] /
        case version when 250 then 1 when 242 then 2 else 4 end;
    end if;
    kbps := case when version=250 then mpeg1[rate>>4] else mpeg2[rate>>4] end;
    pos := pos+(samples/8*1000*kbps)/hz+((rate>>1)&1);
    frames := frames+1;
    if frames*samples>361*hz then raise invalid_parameter_value using message='MP3 too long'; end if;
  end loop;
  -- Small allowance for encoder delay, padding and the seek header.
  if pos<>stop or frames<2 or abs(frames*samples::numeric/hz-seconds)>.25 then
    raise invalid_parameter_value using message='Incomplete MP3 or incorrect duration';
  end if;
  return substring(data from first_frame+1 for stop-first_frame);
end $$;

create function studio_private.set_music(
  p_token uuid,p_revision integer,p_track text,p_audio text,p_duration numeric
) returns public.studio_music language plpgsql security definer set search_path='' as $$
declare
  state public.studio_music;
  clip bytea;
begin
  perform studio_private.require_party(p_token,true);
  if p_track is null or p_track not in ('party','studio','upload')
     or (p_track<>'upload' and (p_audio is not null or p_duration is not null)) then
    raise invalid_parameter_value using message='Invalid Party Room track';
  end if;
  -- Always lock the clock before touching the clip, including during cleanup.
  select * into strict state from public.studio_music where singleton for update;
  if state.revision is distinct from p_revision then
    raise serialization_failure using message='Party Room track changed';
  end if;
  if p_track='upload' then
    if exists (select from studio_private.dj_clip where uploaded_at>clock_timestamp()-interval '15 seconds') then
      raise sqlstate 'PT429' using message='Wait 15 seconds between uploads';
    end if;
    clip := studio_private.check_mp3(p_audio,p_duration);
  end if;

  update studio_private.dj_clip set audio=clip,
    uploaded_at=case when clip is null then uploaded_at else clock_timestamp() end where singleton;
  update public.studio_music set revision=revision+1,track=p_track,started_at=clock_timestamp(),
    duration=p_duration where singleton returning * into state;
  return state;
end $$;

create function studio_private.get_audio(p_token uuid,p_revision integer)
returns text language plpgsql security definer set search_path='' as $$
begin
  perform studio_private.require_party(p_token,false);
  return (
    select replace(encode(c.audio,'base64'),E'\n','')
    from public.studio_music m join studio_private.dj_clip c using (singleton)
    where m.track='upload' and m.revision=p_revision
      and m.started_at+m.duration*interval '1 second'>clock_timestamp()
  );
end $$;

create function public.studio_dj(
  p_token uuid,p_revision integer,p_track text,p_audio text default null,p_duration numeric default null
) returns public.studio_music language sql security invoker set search_path='' as $$
  select studio_private.set_music(p_token,p_revision,p_track,p_audio,p_duration)
$$;
create function public.studio_audio(p_token uuid,p_revision integer)
returns text language sql security invoker set search_path='' as $$
  select studio_private.get_audio(p_token,p_revision)
$$;

create function studio_private.expire_music()
returns void language plpgsql security invoker set search_path='' as $$
begin
  update public.studio_music set revision=revision+1,track='party',started_at=clock_timestamp(),duration=null
    where track='upload' and started_at+duration*interval '1 second'<=clock_timestamp();
  if found then
    update studio_private.dj_clip set audio=null where singleton;
  end if;
end $$;

revoke execute on function studio_private.require_party,studio_private.check_mp3,studio_private.expire_music,
  studio_private.set_music,studio_private.get_audio,public.studio_dj,public.studio_audio
  from public,anon,authenticated;
grant execute on function studio_private.set_music,studio_private.get_audio,public.studio_dj,public.studio_audio
  to anon,authenticated;
select cron.schedule('studio-dj-expiry','* * * * *','select studio_private.expire_music()');
notify pgrst, 'reload schema';
commit;
