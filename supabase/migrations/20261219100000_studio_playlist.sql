begin;

-- Extend the existing clock in place so a playing upload keeps its start time and revision.
alter table public.studio_music
  drop constraint studio_music_track_check,
  add constraint studio_music_track_check check (track in ('party','studio','house','island','arcade','upload'));

create or replace function studio_private.set_music(
  p_token uuid,p_revision integer,p_track text,p_audio text,p_duration numeric
) returns public.studio_music language plpgsql security definer set search_path='' as $$
declare
  state public.studio_music;
  clip bytea;
begin
  perform studio_private.require_party(p_token,true);
  if p_track is null or p_track not in ('party','studio','house','island','arcade','upload')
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

commit;
