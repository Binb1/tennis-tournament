-- More notifications on the iPhone, on top of the pick reminder (0025), which keeps its rules. Four kinds:
--   * join: a tournament I have not joined starts soon. The day before, from 18:00 on the phone's clock, or as soon as its lock is
--     certain, until 2 hours before. Those that lock within 3 days go in the same one, then nothing of this kind for 3 days.
--   * draw: the draw of a tournament I joined came out, and I have nobody for round 1. Not when the pick reminder comes within 6 hours.
--   * pick: the reminder of 0025, about 3 hours before the lock.
--   * result: my player's match is over: through, out, or the tournament won. Once per pick.
-- Never at night on the phone (23:00 to 08:00). Apart from the pick reminder, one at a time: an hour after any other one at least.
-- Nothing about the past: the draws and the results from before this migration have no date, and a phone has the date of its choices.
--   * push_devices.wants: the kinds this phone wants. An app from before this migration wants the pick reminder only.
--   * push_reminders: what was sent, once per player, kind and round (join and draw: the first round of the tournament).
-- Who may get them (push_allowed) and how to stop all: see 0025.
-- Going live: this migration, then the function send-reminders, then the app. Until the function is deployed the one of 0025 goes on with
-- the pick reminder (claim_reminders, which only it uses). Going back: deploy it again, and run the cron.schedule of 0025.

-- ============ When a draw came out, when a match was decided: null = before this migration ============
-- The sync writes its rows again each time: only a new row takes the default.
alter table players add column added_at timestamptz;
alter table players alter column added_at set default now();
alter table player_results add column decided_at timestamptz;
alter table player_results alter column decided_at set default now();

-- ============ What each phone wants, and what was sent ============
alter table push_devices
  add column wants text[] not null default '{pick}'
    check (wants <@ array['join', 'draw', 'pick', 'result'] and cardinality(wants) between 1 and 4),
  add column since timestamptz not null default now(); -- when it chose them, or the last one it added

alter table push_reminders add column kind text not null default 'pick' check (kind in ('join', 'draw', 'pick', 'result'));
alter table push_reminders drop constraint push_reminders_pkey, add primary key (user_id, kind, round_id);

-- ============ The app ============

-- Same answer as reminders_open(). That it exists tells the app that the kinds do too.
create function notifications_open() returns boolean
language sql stable set search_path = public as $$
  select reminders_open();
$$;

-- As in 0025, with what the phone wants. Without p_wants: an app that only knows the pick reminder.
drop function register_push_device(text, text, text, text);
create function register_push_device(p_token text, p_environment text, p_language text, p_time_zone text, p_wants text[] default '{pick}')
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;
  -- A zone Postgres does not know would break due_notifications() for everyone.
  begin
    perform now() at time zone p_time_zone;
  exception when invalid_parameter_value then
    p_time_zone := 'UTC';
  end;
  insert into push_devices as d (token, user_id, environment, language, time_zone, wants)
  values (p_token, auth.uid(), p_environment, p_language, p_time_zone, p_wants)
  on conflict (token) do update
  set user_id = excluded.user_id, environment = excluded.environment, language = excluded.language,
      time_zone = excluded.time_zone, wants = excluded.wants, last_seen_at = now(),
      since = case when d.user_id = excluded.user_id and d.wants @> excluded.wants then d.since else now() end;
end $$;

-- ============ Who gets what now ============

-- The players who may get a notification at this moment, with the clock of the phone used last: it is day there.
create function push_players() returns table (user_id uuid, time_zone text, clock timestamp)
language sql stable set search_path = public as $$
  select phone.*
  from (
    select distinct on (d.user_id) d.user_id, d.time_zone, now() at time zone d.time_zone as clock
    from push_devices d
    order by d.user_id, d.last_seen_at desc
  ) phone
  join profiles player on player.id = phone.user_id and player.deleted_at is null
  where phone.clock::time >= '08:00' and phone.clock::time < '23:00'
    and exists (select 1 from push_allowed a where a.everyone or a.user_id = phone.user_id);
$$;

-- Since when this player wants this kind, on one phone at least. Null: he does not.
create function wants_since(p_user_id uuid, p_kind text) returns timestamptz
language sql stable set search_path = public as $$
  select min(d.since) from push_devices d where d.user_id = p_user_id and p_kind = any (d.wants);
$$;

-- The next round to lock of each tournament.
--   * certain: a real lock, set by the admin or taken from a scheduled match (align_round_locks), with the draw out. Other locks are
--     placeholders, or slide while the previous round is being played.
--   * draw_at: when its first players came in. Null: no draw yet, or from before this migration.
create function next_rounds()
returns table (round_id uuid, tournament_id uuid, tournament_name text, late_join boolean, registering boolean,
               idx int, round_name text, locks_at timestamptz, certain boolean, draw_at timestamptz)
language sql stable set search_path = public as $$
  select n.id, n.tournament_id, n.tournament_name, n.late_join, n.registering, n.idx, n.name, n.locks_at,
         draw.players > 0 and (n.locks_at_manual
           or exists (select 1 from matches m where m.round_id = n.id and m.scheduled_at >= n.locks_at)),
         case when draw.players = draw.dated then draw.at end
  from (
    select distinct on (r.tournament_id) r.*, t.name as tournament_name, t.late_join, t.status = 'registration' as registering
    from rounds r join tournaments t on t.id = r.tournament_id
    where r.locks_at > now() and t.status in ('registration', 'live') and not t.test
    order by r.tournament_id, r.idx
  ) n
  cross join lateral (select count(*) as players, count(p.added_at) as dated, min(p.added_at) as at
                      from players p where p.tournament_id = n.tournament_id) draw;
$$;

-- When the pick reminder of a lock goes, on the phone's clock: 3 hours before, or the evening before at 20:00 when that is at night.
create function reminder_at(p_locks_at timestamptz, p_time_zone text) returns timestamp
language sql immutable as $$
  select case
    -- From 22:45, as cron runs every 10 minutes: 22:55 would be sent after 23:00.
    when x.usual::time >= '22:45' or x.usual::time < '08:00'
      then date_trunc('day', x.usual - interval '8 hours') + interval '20 hours'
    else x.usual
  end
  from (select (p_locks_at - interval '3 hours') at time zone p_time_zone as usual) x;
$$;

-- The pick reminder. Same rules as 0025. entry_status walks every entry: it is read last, and only for somebody.
create or replace function due_reminders()
returns table (user_id uuid, round_id uuid, tournament_id uuid, tournament_name text, round_name text, locks_at timestamptz)
language sql stable set search_path = public as $$
  with player as materialized (
    select * from push_players() p where wants_since(p.user_id, 'pick') is not null
  ),
  no_pick as materialized (
    select e.id as entry_id, e.user_id, r.*
    from next_rounds() r
    join entries e on e.tournament_id = r.tournament_id
    join player on player.user_id = e.user_id
    where r.certain
      and player.clock >= reminder_at(r.locks_at, player.time_zone)
      and not exists (select 1 from push_reminders done
                      where done.user_id = e.user_id and done.kind = 'pick' and done.round_id = r.round_id)
      -- No pick, or on a player make_pick would now refuse: already out, or withdrawn from the draw (0018).
      and not exists (
        select 1 from picks k
        where k.entry_id = e.id and k.round_id = r.round_id
          and not exists (select 1 from player_results pr where pr.player_id = k.player_id and pr.result = 'lost')
          and (exists (select 1 from matches m where k.player_id in (m.player1_id, m.player2_id))
               or not exists (select 1 from matches m where m.tournament_id = r.tournament_id))
      )
  )
  select n.user_id, n.round_id, n.tournament_id, n.tournament_name, n.round_name, n.locks_at
  from no_pick n
  join entry_status s on s.entry_id = n.entry_id and s.alive
  where (select exists (select 1 from no_pick));
$$;

-- One row per player, kind and round. send-reminders puts the rounds of one kind together in one message.
create function due_notifications()
returns table (user_id uuid, kind text, round_id uuid, tournament_id uuid, tournament_name text, round_name text, locks_at timestamptz,
               late_join boolean, entry_id uuid, player_name text, outcome text, to_pick boolean)
language sql stable set search_path = public as $$
  with player as materialized (select * from push_players()),
  next_round as materialized (select * from next_rounds()),

  to_join as (
    select p.user_id, r.*,
           -- The day before its lock, from 18:00, for one of them at least.
           bool_or(p.clock >= date_trunc('day', r.locks_at at time zone p.time_zone) - interval '6 hours') over (partition by p.user_id) as due
    from next_round r
    cross join player p
    where r.idx = 1 and r.registering and r.certain and wants_since(p.user_id, 'join') is not null
      and r.locks_at between now() + interval '2 hours' and now() + interval '3 days'
      and not exists (select 1 from entries e where e.tournament_id = r.tournament_id and e.user_id = p.user_id)
      and not exists (select 1 from push_reminders done where done.user_id = p.user_id and done.kind = 'join'
                        and (done.round_id = r.round_id or done.sent_at > now() - interval '3 days'))
  ),

  -- Only who joined, and asked for it, before the draw came out: the others saw it in the app.
  draw as (
    select p.user_id, r.*
    from next_round r
    join entries e on e.tournament_id = r.tournament_id and e.joined_at < r.draw_at
    join player p on p.user_id = e.user_id
    where r.idx = 1 and r.draw_at > now() - interval '1 day' and wants_since(p.user_id, 'draw') < r.draw_at
      and not exists (select 1 from picks k where k.entry_id = e.id and k.round_id = r.round_id)
      and not exists (select 1 from push_reminders done
                      where done.user_id = p.user_id and done.kind = 'draw' and done.round_id = r.round_id)
      and not (r.certain and reminder_at(r.locks_at, p.time_zone) <= p.clock + interval '6 hours')
  ),

  -- Matches over for 2 days at most, and the locked picks on their players. A player who lost also loses the later rounds he was picked for.
  played as materialized (
    select p.user_id, e.id as entry_id, e.tournament_id, r.id as round_id, r.idx, r.name as round_name, r.locks_at, k.player_id, pr.result
    from player_results pr
    join rounds pr_round on pr_round.id = pr.round_id
    join picks k on k.player_id = pr.player_id
    join rounds r on r.id = k.round_id and r.locks_at <= now()
      and (r.id = pr.round_id or (pr.result = 'lost' and r.idx > pr_round.idx))
    join entries e on e.id = k.entry_id
    join player p on p.user_id = e.user_id
    where pr.decided_at > now() - interval '2 days' and pr.result is not null
      and wants_since(p.user_id, 'result') < greatest(pr.decided_at, r.locks_at)
      and not exists (select 1 from push_reminders done
                      where done.user_id = p.user_id and done.kind = 'result' and done.round_id = r.id)
      -- While the match of an earlier round goes on, nobody knows if he is through, nor with how many points.
      and not exists (
        select 1 from picks before join rounds br on br.id = before.round_id and br.idx < r.idx
        where before.entry_id = e.id
          and not exists (select 1 from player_results x
                          where x.player_id = before.player_id and x.round_id = before.round_id and x.result is not null)
      )
  ),
  result as (
    select y.*, t.name as tournament_name, pl.name as player_name,
           case when y.result = 'lost' then 'out' when y.idx = last.idx then 'title' else 'through' end as outcome,
           y.result = 'won' and exists (select 1 from next_round n where n.tournament_id = y.tournament_id and n.idx = y.idx + 1 and not exists (
             select 1 from picks k where k.entry_id = y.entry_id and k.round_id = n.round_id
               and not exists (select 1 from player_results pr where pr.player_id = k.player_id and pr.result = 'lost')
           )) as to_pick
    from played y
    join entry_status s on s.entry_id = y.entry_id
      and case when y.result = 'won' then s.alive else s.eliminated_round = y.idx end
    join tournaments t on t.id = y.tournament_id and not t.test
    join players pl on pl.id = y.player_id
    cross join lateral (select max(r.idx) as idx from rounds r where r.tournament_id = y.tournament_id) last
    where (select exists (select 1 from played))
      -- The points of a tournament won are counted once it is finished, a moment later.
      and (y.result = 'lost' or y.idx < last.idx or t.status = 'finished')
  ),

  due as (
    select 1 as rank, d.user_id, 'pick' as kind, d.round_id, d.tournament_id, d.tournament_name, d.round_name, d.locks_at,
           false as late_join, null::uuid as entry_id, null as player_name, null as outcome, false as to_pick
    from due_reminders() d
    union all
    select 2, j.user_id, 'join', j.round_id, j.tournament_id, j.tournament_name, j.round_name, j.locks_at, j.late_join, null, null, null, false
    from to_join j where j.due
    union all
    select case when x.outcome = 'title' then 3 else 4 end, x.user_id, 'result', x.round_id, x.tournament_id, x.tournament_name,
           x.round_name, x.locks_at, false, x.entry_id, x.player_name, x.outcome, x.to_pick
    from result x
    union all
    select 5, w.user_id, 'draw', w.round_id, w.tournament_id, w.tournament_name, w.round_name, w.locks_at, false, null, null, null, false
    from draw w
  )
  -- One at a time: the most urgent kind now, the others an hour later. The pick reminders never wait.
  select d.user_id, d.kind, d.round_id, d.tournament_id, d.tournament_name, d.round_name, d.locks_at,
         d.late_join, d.entry_id, d.player_name, d.outcome, d.to_pick
  from (select due.*, min(due.rank) over (partition by due.user_id) as first from due) d
  where d.rank = d.first
    and (d.kind = 'pick' or not exists (select 1 from push_reminders done
                                        where done.user_id = d.user_id and done.sent_at > now() - interval '1 hour'));
$$;

-- Called by send-reminders. Claims before sending, like claim_reminders() of 0025, and adds the points and the phones.
create function claim_notifications()
returns table (user_id uuid, kind text, round_id uuid, tournament_id uuid, tournament_name text, round_name text, locks_at timestamptz,
               late_join boolean, player_name text, outcome text, to_pick boolean, points int, devices jsonb)
language sql security definer set search_path = public as $$
  with due as materialized (
    -- The next run takes the rest. Keep it under 1000: the API returns no more rows than that.
    select * from due_notifications() d order by d.kind <> 'pick', case when d.kind = 'pick' then d.locks_at end, d.user_id limit 500
  ),
  claimed as (
    insert into push_reminders (user_id, kind, round_id) select due.user_id, due.kind, due.round_id from due
    on conflict do nothing
    returning push_reminders.user_id, push_reminders.kind, push_reminders.round_id
  ),
  points as materialized (
    select sp.entry_id, sp.points from season_entry_points sp
    where (select exists (select 1 from due where due.outcome in ('out', 'title')))
  )
  select due.user_id, due.kind, due.round_id, due.tournament_id, due.tournament_name, due.round_name, due.locks_at,
         due.late_join, due.player_name, due.outcome, due.to_pick, points.points,
         (select jsonb_agg(jsonb_build_object('token', d.token, 'environment', d.environment,
                                              'language', d.language, 'time_zone', d.time_zone))
          from push_devices d where d.user_id = due.user_id and due.kind = any (d.wants))
  from due
  join claimed on claimed.user_id = due.user_id and claimed.kind = due.kind and claimed.round_id = due.round_id
  left join points on points.entry_id = due.entry_id;
$$;

revoke execute on function notifications_open(), register_push_device(text, text, text, text, text[]) from public, anon;
grant execute on function notifications_open(), register_push_device(text, text, text, text, text[]) to authenticated;
revoke execute on function push_players(), wants_since(uuid, text), next_rounds(), reminder_at(timestamptz, text), due_notifications(),
  claim_notifications() from public, anon, authenticated;
grant execute on function claim_notifications() to service_role;

-- ============ Cron: the job of 0025, for every kind ============
select cron.unschedule('send-reminders');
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
  ) where exists (select 1 from public.due_notifications());
  $$
);
