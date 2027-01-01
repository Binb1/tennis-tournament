-- Pick reminders on the iPhone: a player still alive, with no valid pick for the round about to lock, gets one push about
-- 3 hours before the lock. If that is at night on his phone (23:00 to 08:00), it goes the evening before, about 20:00.
--   * push_devices: one row per phone that wants reminders (the app's toggle adds and removes it).
--   * push_reminders: what was sent, once per player and round, even if the lock moves.
--   * push_allowed: who may get reminders. Empty = nobody.
--       One account:  insert into push_allowed (user_id) select id from auth.users where email = '<e-mail>';
--       Everyone:     insert into push_allowed (everyone) values (true);
--       Stop all:     delete from push_allowed;
--   * The Edge Function send-reminders sends them. Cron wakes it every 10 minutes, only when a reminder is due.
-- A deleted account gets nothing more, and its rows go with its login.

-- ============ Tables: nobody reads or writes them directly ============
create table push_devices (
  token text primary key check (token ~ '^[0-9a-f]{64,200}$'),
  user_id uuid not null references auth.users (id) on delete cascade,
  environment text not null check (environment in ('sandbox', 'production')),
  language text not null check (char_length(language) <= 100), -- the app's locale, "fr-FR": how times are written
  time_zone text not null,                                     -- "Europe/Paris"
  last_seen_at timestamptz not null default now()
);
create index on push_devices (user_id);

create table push_reminders (
  user_id uuid not null references auth.users (id) on delete cascade,
  round_id uuid not null references rounds (id) on delete cascade,
  sent_at timestamptz not null default now(),
  primary key (user_id, round_id)
);

create table push_allowed (
  user_id uuid unique references auth.users (id) on delete cascade,
  everyone boolean not null default false,
  check (everyone = (user_id is null)) -- an account that was not found must not open it to everyone
);

alter table push_devices enable row level security;
alter table push_reminders enable row level security;
alter table push_allowed enable row level security;
revoke all on push_devices, push_reminders, push_allowed from anon, authenticated;
grant select, delete on push_devices, push_reminders to service_role;

-- ============ The app ============

-- Can this account get reminders? The app offers them only then.
create function reminders_open(p_user_id uuid default auth.uid()) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from push_allowed where everyone or user_id = p_user_id);
$$;

-- This phone wants reminders. Called at each launch; a token held by another account moves to the caller.
create function register_push_device(p_token text, p_environment text, p_language text, p_time_zone text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;
  -- A zone Postgres does not know would break due_reminders() for everyone.
  begin
    perform now() at time zone p_time_zone;
  exception when invalid_parameter_value then
    p_time_zone := 'UTC';
  end;
  insert into push_devices (token, user_id, environment, language, time_zone)
  values (p_token, auth.uid(), p_environment, p_language, p_time_zone)
  on conflict (token) do update
  set user_id = excluded.user_id, environment = excluded.environment, language = excluded.language,
      time_zone = excluded.time_zone, last_seen_at = now();
end $$;

create function unregister_push_device(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from push_devices where token = p_token and user_id = auth.uid();
$$;

-- ============ Who gets a reminder now ============
create function due_reminders()
returns table (user_id uuid, round_id uuid, tournament_id uuid, tournament_name text, round_name text, locks_at timestamptz)
language sql stable set search_path = public as $$
  with next_round as (
    select distinct on (r.tournament_id) r.*, t.name as tournament_name
    from rounds r join tournaments t on t.id = r.tournament_id
    where r.locks_at > now() and t.status in ('registration', 'live') and not t.test
    order by r.tournament_id, r.idx
  ),
  -- Only a real lock: set by the admin, or taken from a scheduled match (align_round_locks). Other locks are
  -- placeholders, or slide while the previous round is being played.
  firm as (
    select * from next_round r
    where (r.locks_at_manual or exists (select 1 from matches m where m.round_id = r.id and m.scheduled_at >= r.locks_at))
      and exists (select 1 from players p where p.tournament_id = r.tournament_id)
  ),
  -- The phone used last says what time it is for the player.
  phone as (
    select distinct on (d.user_id) d.user_id, d.time_zone
    from push_devices d
    order by d.user_id, d.last_seen_at desc
  )
  select s.user_id, r.id, r.tournament_id, r.tournament_name, r.name, r.locks_at
  from firm r
  join entry_status s on s.tournament_id = r.tournament_id and s.alive
  join profiles player on player.id = s.user_id and player.deleted_at is null
  join phone on phone.user_id = s.user_id
  -- Local times of the phone.
  cross join lateral (select now() at time zone phone.time_zone as now,
                             (r.locks_at - interval '3 hours') at time zone phone.time_zone as usual) clock
  where clock.now >= case
      -- From 22:45, as cron runs every 10 minutes: 22:55 would be sent after 23:00.
      when clock.usual::time >= '22:45' or clock.usual::time < '08:00'
        then date_trunc('day', clock.usual - interval '8 hours') + interval '20 hours'
      else clock.usual
    end
    -- A lock known too late for the evening before waits for the morning.
    and clock.now::time >= '08:00' and clock.now::time < '23:00'
    and reminders_open(s.user_id)
    and not exists (select 1 from push_reminders done where done.user_id = s.user_id and done.round_id = r.id)
    -- No pick, or on a player make_pick would now refuse: already out, or withdrawn from the draw (0018).
    and not exists (
      select 1 from picks k join player_status p on p.player_id = k.player_id
      where k.entry_id = s.entry_id and k.round_id = r.id and not p.lost
        and (exists (select 1 from matches m where k.player_id in (m.player1_id, m.player2_id))
             or not exists (select 1 from matches m where m.tournament_id = r.tournament_id))
    );
$$;

-- Called by send-reminders. Claims each reminder before it is sent, so two runs never send the same one; the function
-- deletes the claim when Apple did not take it, and the next run tries again until the lock.
create function claim_reminders()
returns table (user_id uuid, round_id uuid, tournament_id uuid, tournament_name text, round_name text, locks_at timestamptz, devices jsonb)
language sql security definer set search_path = public as $$
  with due as (
    select * from due_reminders() order by locks_at limit 500 -- the next run takes the rest
  ),
  claimed as (
    insert into push_reminders (user_id, round_id) select due.user_id, due.round_id from due
    on conflict do nothing
    returning push_reminders.user_id, push_reminders.round_id
  )
  select due.*, (select jsonb_agg(jsonb_build_object('token', d.token, 'environment', d.environment,
                                                     'language', d.language, 'time_zone', d.time_zone))
                 from push_devices d where d.user_id = due.user_id)
  from due join claimed on claimed.user_id = due.user_id and claimed.round_id = due.round_id;
$$;

revoke execute on function reminders_open(uuid), register_push_device(text, text, text, text), unregister_push_device(text)
  from public, anon;
grant execute on function reminders_open(uuid), register_push_device(text, text, text, text), unregister_push_device(text)
  to authenticated;
revoke execute on function due_reminders(), claim_reminders() from public, anon, authenticated;
grant execute on function claim_reminders() to service_role;

-- ============ Cron: same secret as sync-results (0003) ============
select cron.schedule(
  'send-reminders',
  '*/10 * * * *',
  $$
  select net.http_post(
    url := 'https://ofwcmfjpzxsjyklslxxj.supabase.co/functions/v1/send-reminders',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret')
    ),
    body := '{}'::jsonb
  ) where exists (select 1 from public.due_reminders());
  $$
);
