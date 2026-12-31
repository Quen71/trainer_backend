# Tests (`test/`)

This directory contains **unit tests** and **integration tests** for the `trainer_backend` package.

## Layout

| Area | Role |
|------|------|
| **`unit/`** | Fast, isolated tests (no live Supabase project). Mirrors `lib/` under `exceptions/`, `services/`, etc. |
| **`integration/`** | Tests against a real Supabase project (Flutter client / PostgREST). |
| **`fixtures/`** | Shared data builders and env-backed test accounts for integration suites. |
| **`helpers/`** | Shared utilities (e.g. cleanup) for integration tests. |

## Unit tests (`test/unit/`)

These cover pure Dart behaviour: exception mapping, validators, and similar code paths that do not require `unit-test.env` or network access to your test project.

```
test/unit/
├── bundled_env_test.dart                                    # The .env shipped in the apps holds public keys only
├── exceptions/
│   ├── trainer_backend_exception_test.dart                  # TrainerBackend*Exception mapping
│   ├── trainer_backend_history_exception_test.dart          # RpcGuard: a note missing or another athlete's → TrainerBackendHistoryException
│   ├── trainer_backend_joker_exception_test.dart            # RpcGuard: Jokers on days not allowed → TrainerBackendJokerException, with these days
│   ├── trainer_backend_program_exception_test.dart          # RpcGuard: a program missing or another athlete's → TrainerBackendProgramException
│   ├── trainer_backend_session_measures_exception_test.dart # RpcGuard: refused measures writes → TrainerBackendSessionMeasuresException
│   └── trainer_backend_weekly_goal_exception_test.dart      # RpcGuard: a goal with sessions missing or another athlete's → TrainerBackendWeeklyGoalException, with their IDs
├── models/
│   ├── api/
│   │   └── create_session_log_response_test.dart # records content optional: built and read without it
│   ├── goal/
│   │   ├── past_training_weeks_test.dart      # A page of older weeks read, and an empty last one
│   │   └── training_week_test.dart            # Goal and week read, with or without a goal; rest day; a goal that only starts the next week; finished weeks and Semaines de suite; the Prochaine séance; reasons of a Joker; a session hidden by the offer; unknown states and verdicts left out; what is sent to place a session
│   └── history/
│       ├── exercise_log_test.dart             # isSkipped on sets and exercises; exercise ID and starting objective read, never written
│       ├── latest_training_test.dart          # Last session and last record read, a record of an unknown kind left out
│       ├── planned_session_snapshot_test.dart # Planned session snapshot sent and read back, ignored when unreadable
│       ├── round_log_test.dart                # isCompleted on rounds
│       ├── session_log_local_day_test.dart    # Local day sent as a date alone and read back, in the four formats
│       └── session_log_records_test.dart      # Records content read (max weight, reps at a weight, record equalled, main record, AMRAP score, load histogram with each element's place, beaten since, local day of each session dated), unknown record kinds, verdicts and stars left out
└── services/
    └── auth_service_state_stream_test.dart    # Auth stream over a fake HTTP client: kept open and signed in when a refresh fails offline, signed out when it is refused, other errors received
```

Run them with:

```bash
flutter test test/unit/
```

## Integration tests (`test/integration/`)

Integration tests run against a real Supabase project (via the Flutter client / PostgREST). They cover:

1. **`lib/services`** — CRUD flows and RPCs aligned with the app (programs, sessions, history and its records content, weekly goal and training week, subscriptions).
2. **Subscription limits** (Free / Basic / Premium) — quotas enforced in the database and verified via `ProgramsService` and usage counters.

**RevenueCat** methods on `SubscriptionsService` (offerings, purchases, etc.) are **not** tested here: they require a real store environment. There is no dedicated test file for `AuthService` in this folder.

## Structure (integration + shared assets)

```
test/
├── unit/                        # Unit tests (see above)
├── fixtures/
│   ├── test_accounts.dart       # Test accounts (Free / Basic / Premium)
│   ├── test_programs.dart       # Test programs and sessions
│   ├── test_session_logs.dart   # Session logs (history)
│   └── README.md                # Fixtures documentation
├── helpers/
│   ├── cleanup_helper.dart      # Test data cleanup
│   ├── session_log_helper.dart  # Stored sessions, recorded sessions, raw create_session_log, Notes list lookup, session IDs a note holds, whether it is kept as having made a record
│   ├── weekly_goal_helper.dart  # Date in Paris, first weekday that places today where a test needs it, goals and Jokers saved and weeks read around today, older weeks read by pages, sessions recorded on a day, goals and Jokers dated in the past
│   ├── service_role_helper.dart # The only place that uses TEST_SERVICE_ROLE_KEY: goals and Jokers dated in the past, and erased, for the test account signed in
│   └── records_helper.dart      # Sessions recorded at chosen dates with chosen sets, rounds (weights and reps), AMRAP rounds (several exercises, unfinished last round, snapshot duration), skipped elements, a planned session snapshot and a local day
├── integration/
│   ├── test_setup.dart          # Supabase init + sign-in / cleanup
│   ├── programs/
│   │   ├── programs_service_test.dart    # ProgramsService
│   │   └── exercise_names_test.dart      # One exercise per normalized name
│   ├── sessions/
│   │   └── sessions_service_test.dart    # SessionsService
│   ├── history/
│   │   ├── history_service_test.dart     # HistoryService
│   │   ├── history_kept_after_deletion_test.dart  # Notes kept after deletions and renames
│   │   ├── planned_session_snapshot_test.dart     # Planned session snapshot kept as sent
│   │   ├── round_completion_test.dart   # is_completed on round logs
│   │   ├── latest_training_test.dart    # Last session and last record, within the limits of the offer
│   │   ├── local_day_test.dart          # Local day kept with each recorded session (ADR 0006)
│   │   ├── records_test.dart            # Records content of a note (ADR 0005)
│   │   ├── amrap_score_test.dart        # AMRAP score in the records content of a note
│   │   ├── load_histogram_test.dart     # Histogramme des charges in the records content of a note
│   │   ├── session_log_with_records_test.dart  # A note read with its records content; « de l'époque »
│   │   ├── starting_objective_test.dart # Exercise ID and starting objective missed on each element of a note
│   │   └── session_measures_test.dart    # setSessionLogMeasures + measures in history
│   ├── goal/
│   │   ├── weekly_goal_test.dart        # Saving the Objectif de la semaine: versions, days of placement, names, refusals (ADR 0007)
│   │   ├── weekly_goal_deletion_test.dart # The goal once one of its sessions, or its program, is deleted
│   │   ├── past_weeks_test.dart         # The finished weeks, the Jokers, the Semaines de suite, the history of the offer
│   │   ├── set_jokers_test.dart         # Putting, changing and removing Jokers, and the weeks they are allowed in
│   │   ├── past_weeks_pages_test.dart   # The weeks older than the last four, by pages
│   │   ├── next_session_test.dart       # The Prochaine séance: today, the days after, the next week, what is never proposed
│   │   └── training_week_test.dart      # The current week: days, states, count, sessions done early, caught up, extra or placed on a day already passed, goal met, names, without a goal
│   ├── profile/
│   │   └── profile_service_test.dart     # ProfileService (measures consent)
│   └── subscriptions/
│       ├── subscriptions_service_test.dart  # getUserSubscriptionSummary (Supabase)
│       ├── free_plan_limits_test.dart
│       ├── basic_plan_limits_test.dart
│       └── premium_plan_limits_test.dart
└── README.md                    # This file
```

## Coverage by service

| Test file | Service(s) | Main methods / theme |
|-----------|------------|----------------------|
| `integration/programs/programs_service_test.dart` | `ProgramsService` | `createFullProgram`, `fetchUserPrograms`, `updateFullProgram`, `addSessionToProgram`, `deleteSession`, `deleteProgram`, favorites — Classic, AMRAP, EMOM, HIIT session types; `fetchFavoritePrograms`: every favorite, older than the 10 latest programs included, the most recent program first, whole, none, never another athlete's; `fetchProgram`: whole, another athlete's program gives the same `TrainerBackendProgramException` as a missing one |
| `integration/programs/exercise_names_test.dart` | `ProgramsService`, `SessionsService` | One exercise per name whatever the case or spaces, accents count; the last spelling typed shows in every session |
| `integration/sessions/sessions_service_test.dart` | `SessionsService` (+ creation via `ProgramsService`) | `updateFullSession` for all four session types |
| `integration/history/history_service_test.dart` | `HistoryService` | `createSessionLog`, `fetchUserSessionsLogs` for all four log types; "skipped elements" group: skipped sets and exercises kept with the athlete's last target, and what the next session's objectives start from |
| `integration/history/round_completion_test.dart` | `HistoryService` | `is_completed` on each round log: an unfinished last round kept and read back in the detail and the list; a round sent without it reads as completed (raw `create_session_log`) |
| `integration/history/local_day_test.dart` | `HistoryService`, `AuthService` | Local day of a recorded session: the day sent is kept and read back in the response, the list, the detail and the profile; kept as sent when it is neither the day of `started_at` nor that of the recording; a session sent without one (raw `create_session_log`, as the installed app does) takes the day of `started_at` in Paris, winter and summer; in the records content, each bar of the histogram and what has beaten a record, a progress or an AMRAP score since come with the day kept with their session |
| `integration/history/latest_training_test.dart` | `HistoryService` | `fetchLatestTraining`, one rule per test: last session (name, local day, duration, note), the last one done and not the last recorded, one without a performed element ignored, none, never another athlete's; last record: of the last session that made one, none, a record or an AMRAP score equalled does not count, max weight before reps at a weight, first exercise between two of a kind, AMRAP score before all; whether a session made one is kept from the recording on (read from the table), and follows a session recorded later but done before, the deletion of an earlier note and of the program session of an AMRAP score; limits: 7th day visible and 8th hidden in Free, a record too old beside a visible session, no limit in Premium; the phone's date used one day away from the date in Paris, ignored further. Premium account, Free for the limits |
| `integration/history/planned_session_snapshot_test.dart` | `HistoryService` | Planned session snapshot kept as sent (AMRAP duration, EMOM and HIIT round number), read back in the response and the list; a session without one, with an unknown version or with unreadable content (raw `create_session_log`) records and reads normally |
| `integration/history/records_test.dart` | `HistoryService` | The records content returned by `createSessionLog`, one rule per test: max weight record with the value before and its set, equal weight, first time, only earlier sessions, another format, another program, skipped sets, old 0-rep sets, one exercise at two places, AMRAP / EMOM / HIIT; since the last time of the session: progress (heavier, more reps), equality, no verdict on a drop, heavier with fewer reps, best set vs best set, most recent earlier time, exercise skipped or missing the last time, another session, deleted program session (read through `fetchSessionLogWithRecords`), session then program deleted (the note and its whole records content as before, except what the link to the session gives), AMRAP / EMOM / HIIT, HIIT equality and HIIT without weight; max reps at a weight: with the reps before, a weight never practiced, a heavier weight with as many reps before or in the same session, AMRAP / EMOM rounds, never in HIIT; body weight: most reps in one set, first weight added as a max weight record; record equalled: after a last time below it, not after the same performance, not below the record, record made in another session, no last time, HIIT; main record: max weight, else reps at the heaviest weight, never a record equalled |
| `integration/history/amrap_score_test.dart` | `HistoryService` | The AMRAP score in the records content returned by `createSessionLog`, one rule per test: completed rounds then reps of the unfinished round, a fully skipped round not counted, a skipped exercise of the unfinished round adds no reps, no score in another format; record (beats every earlier time, with the best score before), more reps at equal rounds, more reps with fewer rounds is none, never the first time, record equalled after a most recent time below it, not after the same score; since the most recent time: progress with its score, nothing for the same score or a drop; times compared: not another duration, not without a snapshot or with an unknown version (earlier or the note itself), even with changed exercises and reps, despite skipped elements and missed objectives, not another program session, not a later time, nothing after the program session is deleted (read through `fetchSessionLogWithRecords`) |
| `integration/history/load_histogram_test.dart` | `HistoryService` | The Histogramme des charges of each exercise in the records content returned by `createSessionLog`, one rule per test: one entry per session where the exercise was performed, oldest first, later sessions included, with its date, session name, sets, max weight and volume; another program session (not the same session); no entry when nothing remains of the exercise, skipped sets never in it; not another format; one entry for two places; AMRAP / EMOM passes and intervals with their round; HIIT efforts without volume; stars: max weight record still holding (full) or beaten since (empty), a later session as heavy does not beat it, reps record at a weight beaten by more reps or as many heavier, still holding after fewer reps heavier, none for a record equalled, HIIT; body weight: reps while only ever at body weight, then the weight over the whole history with 0 kg bars; current record over the whole history; sheet: none the first time, even with later sessions, none never performed, one after an earlier session, none in HIIT never loaded; the sets of two places told apart by their place |
| `integration/history/session_log_with_records_test.dart` | `HistoryService` | `fetchSessionLogWithRecords`, one rule per test: the note as the Notes list reads it (starting objectives included) with its records content in one call, another athlete's note gives the same `TrainerBackendHistoryException` as a missing one, the records content alone is not callable; « de l'époque » with the current record, its date and the gap: a max weight record still true after the same weight with more reps, beaten by a heavier later session of any program; a reps record beaten by as many reps at its weight or heavier (the best of them), not by a heavier weight with fewer reps, beaten by more reps at its weight; a record equalled beaten by more reps at its weight, not by the same performance; the last time beaten by the same program session redone better, not by another session, nor heavier with fewer reps; the AMRAP score's record and progress beaten by a later time at equal duration scoring more, not by the same score nor another duration; the note's star agrees with its records |
| `integration/history/starting_objective_test.dart` | `HistoryService` | The note read through `get_session_log_by_id` (the `createSessionLog` response and the Notes list): `exercise_id` on each exercise, and on each element the starting objective of its place in the planned session snapshot and whether it is missed: lower weight or same weight with fewer reps (Classic sets), a heavier weight never, a skipped set never, the same exercise at two places, after the program is deleted, without a snapshot, with an unknown version; AMRAP / EMOM rounds, HIIT (weight only) |
| `integration/history/history_kept_after_deletion_test.dart` | `ProgramsService`, `SessionsService`, `HistoryService`, `AuthService` | Deleting a program, a session or a practised exercise keeps the notes with their names, format and performances; the ID of the session is copied into the note at recording and stays there once the session or its program is deleted, while the ordinary link is emptied (ADR 0007; read from the table, no call returns it); renames leave old notes alone; deleting an account with history succeeds (throwaway account from `create_test_user`) |
| `integration/history/session_measures_test.dart` | `HistoryService`, `AuthService` | `setSessionLogMeasures` (with / without consent, another athlete's log, partial measures, frozen once written), measures in `fetchUserSessionsLogs` and the profile's logs. Premium account, Free as the other athlete |
| `integration/goal/weekly_goal_test.dart` | `WeeklyGoalService` | `setWeeklyGoal`, one rule per test: the goal returned whole with the week up to date and read again the same, the program of each session, a goal replaced, two sessions of a day in the order they were placed, the same session several times, up to ten a day; versions: a week that has ended keeps its goal, the last version of the day prevails, a change holds for its whole week, a session that stays in its place keeps the day it was placed on (each time it is placed on its own); names: current after a rename, the last one known once the session is deleted; refusals: empty, more than ten a day, a deleted session (named, nothing saved), another athlete's session as a missing one; the versions cannot be deleted directly; deleting the account erases the goal, its versions and the Jokers (throwaway account from `create_test_user`). Premium account, Free as the other athlete |
| `integration/goal/weekly_goal_deletion_test.dart` | `ProgramsService`, `WeeklyGoalService` | `deleteSession` and `deleteProgram`, one rule per test, each for both: the placed session leaves the goal, this week and the next, everywhere it is placed; the others keep their order, the day they were placed on and the moment (one placed on a day already passed and done after still starts the next week); already done, it becomes an extra session and the target goes down; the week is met when the sessions left are all done; the last placed session empties the goal, until another one is saved; deleted on the first day of the week on the phone, the week that has just ended keeps the session, its name and its verdict; without a date (raw call with the ID alone, as the installed app sends it) or with one too far, the date in Paris; a session not placed changes nothing; another athlete's is refused and leaves their goal; a finished week keeps its verdict, its place in the Semaines de suite and the last known name of the session; the Semaines de suite take the current week when the deletion makes it met, lose it when the goal is emptied, are then not returned, and go on with the next goal. A program takes all its placed sessions out; the last session of a program is refused and the goal stays. Premium account, Free as the other athlete |
| `integration/goal/past_weeks_test.dart` | `WeeklyGoalService` | `fetchTrainingWeek`, one rule per test: the last four finished weeks, the most recent first, none before that of the first goal; verdicts: met, missed (a session not done is no longer to catch up), only once the last day has passed, no goal before it starts or once emptied, a session placed on a day already passed done before that moment or after it on the same day, weeks cut by the first weekday sent; judged on the last goal saved by the end of the week, a new one leaves them; Jokers: each session of the day not done lowers the target, the five reasons, a session done all the same counts, a week excused even with an extra session, met with one done, missed with another day not done, the Joker stays on its day when the session moves, the current week, a session placed several times, one that starts the next week, never another athlete's, not deletable directly; Semaines de suite: over the whole history, the current week as soon as it is met, interrupted by a missed week only, the length of each run, neither an excused week nor weeks without a goal, none without a goal; offer: done 8 days ago, a session keeps its tick and its days alone in Free, done 7 days ago it shows, both count, one not done keeps its name. Past goals and Jokers written with the service key. Premium account, Free for the offer and as the other athlete |
| `integration/goal/set_jokers_test.dart` | `WeeklyGoalService` | `setJokers`, one rule per test: several days at once excused with the reason, a missed week excused gives the Semaines de suite back, the answer is what `fetchTrainingWeek` reads, the five reasons, without a goal, the same day sent twice; another reason replaces the first; removed, the row is gone and the session is to be done again, the other days stay; allowed from the first day of the fourth last finished week to the last day of the current one, days to come included, by the first weekday and the date of the phone, a date too far ignored; one day refused, putting or removing, and nothing changes; without any day, an unknown reason, a first weekday that is none; never another athlete's. Premium account, Free as the other athlete |
| `integration/goal/past_weeks_pages_test.dart` | `WeeklyGoalService` | `fetchPastWeeks`, one rule per test: ten weeks per page, the most recent first, from the one before the last four down to that of the first goal, none missing nor twice; the last page told, a full one included, the next one empty; none when the first goal is too recent or missing; the whole length of Semaines de suite over two pages; a week without a goal with the sessions done; beyond the history of the offer, the tick and the day alone in Free; never another athlete's; the date in Paris when the phone's is too far; a negative page refused. Past goals written with the service key. Premium account, Free for the offer and as the other athlete |
| `integration/goal/next_session_test.dart` | `WeeklyGoalService` | `fetchTrainingWeek`, the Prochaine séance, one rule per test: that of today as long as it is not done, with its day, name and program; both when two are left, in the order they were placed, then the one left; all those left when there are more; once done (today still shows it) or on a rest day, the nearest of the days after, the first placed alone when that day has two, the same session placed again, that of the next week once nothing is left; never one missed, done early, excused by a Joker (written with the service key), placed on a day already passed, deleted, nor another athlete's; under its current name; none without a goal. Premium account, Free as the other athlete |
| `integration/goal/training_week_test.dart` | `WeeklyGoalService` | `fetchTrainingWeek`, one rule per test: seven days from each of the seven first weekdays, another first weekday refused; the phone's date used one day away from the date in Paris, ignored further, when reading and when saving; states: today, upcoming, to catch up, rest day, done with its note, not done without a performed element nor by another session, one session done ticks one place; done on another day: early or caught up, on the day it was done and on its planned day, only within its week, after the sessions placed on that day; a session placed several times: that of the day, then the oldest missed, then the next to come, and what a session ticked stays; extra sessions: not placed, one more than planned, removed from the goal once done (2 of 3 turns into 1 of 2 and 1 extra); goal met as soon as every placed session is done, never thanks to an extra one; placed on a day already passed: starts the next week, to be done then, counts this week when already done, earlier the same day included, or recorded after or by a phone whose clock is ahead; done after it was placed, the same day or a later one, it ticks the next place to come or is an extra session, even once the goal is saved again; ticked after one really missed and before one to come, a whole goal that starts the next week is not judged; names: that of the day once done, the current one otherwise, no ID once deleted; without a goal: the sessions done, not judged, those of the weeks around left out; whether there is a program; never another athlete's. Premium account, Free as the other athlete |
| `integration/profile/profile_service_test.dart` | `ProfileService` | Measures consent granted / refused with date and policy version; every answer in the consent journal; withdrawal erases the account's measures and not another athlete's. Basic account, Free as the other athlete |
| `integration/subscriptions/subscriptions_service_test.dart` | `SubscriptionsService` | `getUserSubscriptionSummary` (Free, Basic, Premium) |
| `integration/subscriptions/*_plan_limits_test.dart` | `ProgramsService`, `SubscriptionsService` | Per-plan caps (programs, sessions, exercises, counters); days of history in the subscription summary and in the limits of the offer: 7 in Free, the whole history (`historyDays` null) in Basic and Premium |

**Programs / sessions / history** service tests usually use the **Premium** account (`TestAccounts.premiumUser`) to avoid quota interference. Each test registers `addTearDown` to delete the data it creates.

### Parallel execution

These files share the same Premium user. For more deterministic results when multiple files run in parallel (test explorer, CI), prefer:

```bash
flutter test test/integration/ --concurrency=1
```

## Prerequisites

1. **Dedicated Supabase test project** (recommended)
   - Migrations applied
   - Entitlements configured (Free, Basic, Premium)

2. **Environment file**
   - Create a `unit-test.env` file at the project root (gitignored) with the Supabase URL, anon key, service key, and test account credentials

## Test account setup

### 1. Create users

Create accounts in Supabase Auth whose **emails and passwords** match `unit-test.env`. Credentials must never be committed.

| Plan | `unit-test.env` variables | Expected plan |
|------|---------------------------|---------------|
| Free | `TEST_FREE_EMAIL` / `TEST_FREE_PASSWORD` | Free |
| Basic | `TEST_BASIC_EMAIL` / `TEST_BASIC_PASSWORD` | Basic |
| Premium | `TEST_PREMIUM_EMAIL` / `TEST_PREMIUM_PASSWORD` | Premium |

### 2. Subscriptions in the database

#### Free account
- Replace `YOUR_FREE_EMAIL` with the value of `TEST_FREE_EMAIL`.
- No explicit subscription required — falls back to Free automatically.

#### Basic account
- Replace `YOUR_BASIC_EMAIL` with `TEST_BASIC_EMAIL`.

```sql
SELECT id FROM auth.users WHERE email = 'YOUR_BASIC_EMAIL';

INSERT INTO subscriptions (user_id, entitlement_key, status, started_at, expires_at, is_trial)
VALUES (
  'USER_ID',
  'Basic',
  'active',
  NOW(),
  NOW() + INTERVAL '30 days',
  false
);
```

#### Premium account
- Replace `YOUR_PREMIUM_EMAIL` with `TEST_PREMIUM_EMAIL`.

```sql
SELECT id FROM auth.users WHERE email = 'YOUR_PREMIUM_EMAIL';

INSERT INTO subscriptions (user_id, entitlement_key, status, started_at, expires_at, is_trial)
VALUES (
  'USER_ID',
  'Premium',
  'active',
  NOW(),
  NOW() + INTERVAL '30 days',
  false
);
```

### 3. Verify entitlements

```sql
SELECT * FROM entitlements WHERE entitlement_key IN ('Free', 'Basic', 'Premium');
```

Expected limits (adjust if your schema differs):

| Entitlement | max_programs | max_sessions_per_program | max_exercises_per_session | history_days |
|-------------|--------------|--------------------------|---------------------------|--------------|
| Free | 1 | 2 | 6 | 7 |
| Basic | 5 | 10 | 15 | NULL (whole history) |
| Premium | NULL (unlimited / large caps in app) | 30 | 20 | NULL (whole history) |

### 4. Optional helper SQL script

After creating users via Auth:

```sql
CREATE OR REPLACE FUNCTION create_test_subscription(
  p_email TEXT,
  p_entitlement_key TEXT,
  p_status TEXT,
  p_expires_at TIMESTAMPTZ
) RETURNS UUID AS $$
DECLARE
  v_user_id UUID;
BEGIN
  SELECT id INTO v_user_id FROM auth.users WHERE email = p_email;

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'User not found: %', p_email;
  END IF;

  INSERT INTO subscriptions (user_id, entitlement_key, status, started_at, expires_at, is_trial)
  VALUES (v_user_id, p_entitlement_key, p_status, NOW(), p_expires_at, false)
  ON CONFLICT (user_id) DO UPDATE
  SET entitlement_key = p_entitlement_key,
      status = p_status,
      expires_at = p_expires_at;

  RETURN v_user_id;
END;
$$ LANGUAGE plpgsql;

SELECT create_test_subscription('YOUR_BASIC_EMAIL', 'Basic', 'active', NOW() + INTERVAL '30 days');
SELECT create_test_subscription('YOUR_PREMIUM_EMAIL', 'Premium', 'active', NOW() + INTERVAL '30 days');

DROP FUNCTION create_test_subscription(TEXT, TEXT, TEXT, TIMESTAMPTZ);
```

## Running tests

### Environment variables (`unit-test.env` at project root)

| Variable | Description |
|----------|-------------|
| `TEST_BASE_URL` | Supabase project URL (test environment) |
| `TEST_ANON_KEY` | Supabase anon key (test environment) |
| `TEST_SERVICE_ROLE_KEY` | Secret key (`sb_secret_…`) of the **test** project, from its dashboard (Settings, API Keys). See below |
| `TEST_FREE_EMAIL` / `TEST_FREE_PASSWORD` | Free account |
| `TEST_BASIC_EMAIL` / `TEST_BASIC_PASSWORD` | Basic account |
| `TEST_PREMIUM_EMAIL` / `TEST_PREMIUM_PASSWORD` | Premium account |

The `unit-test.env` file is gitignored and must not be committed. Copy it into each worktree that runs the tests.

`TEST_SERVICE_ROLE_KEY` bypasses every rule of access. The calls of the app only take the date of the day, one day away at most, and no athlete can delete their goals and Jokers directly, so the tests on the weekly goal use it to write goals and Jokers dated in the past for the test accounts, and to erase them, through `helpers/service_role_helper.dart` and nothing else. It never goes in `lib/`, `example/` or `.env`, and production has none. Without it, these tests fail with "Missing TEST_SERVICE_ROLE_KEY in unit-test.env"; the others run.

### Commands

```bash
# All integration tests
flutter test test/integration/

# By area
flutter test test/integration/programs/
flutter test test/integration/sessions/
flutter test test/integration/history/
flutter test test/integration/goal/
flutter test test/integration/profile/
flutter test test/integration/subscriptions/

# Individual files (examples)
flutter test test/integration/programs/programs_service_test.dart
flutter test test/integration/subscriptions/free_plan_limits_test.dart

# Single test by name
flutter test test/integration/subscriptions/free_plan_limits_test.dart --name "should create 1 program successfully"

# Manual dev: seed programs + sessions + exercises for long-list QA (Premium)
fvm flutter test test/tools/seed_pagination_programs_test.dart
# Optional overrides:
# SEED_PAGINATION_PROGRAM_COUNT=10 \
# SEED_PAGINATION_SESSIONS_PER_PROGRAM=30 \
# SEED_PAGINATION_EXERCISES_PER_SESSION=30 \
# fvm flutter test test/tools/seed_pagination_programs_test.dart
```

See `test/tools/seed_pagination_programs_test.dart`. Signs in as `TEST_PREMIUM_EMAIL` without wiping the account; only replaces programs whose name starts with `Pagination seed`. Defaults: 25 programs, each with 25 classic sessions and 25 exercises per session.

```bash
# Manual dev: wipe the Premium account, then seed store-screenshot data
# (realistic programs of every type, plus 4 pages of history).
# This deletes pagination seeds and anything else on that account.
fvm flutter test test/tools/seed_store_screenshots_test.dart
```

See `test/tools/seed_store_screenshots_test.dart`. Signs in as `TEST_PREMIUM_EMAIL`, deletes that user's programs, session logs and custom exercises, then creates the catalog in `test/fixtures/store_screenshot_programs.dart`. The integration suite uses the same account and will wipe this data if you run it afterwards.

## What each suite covers

- **Per-plan limits** (`free_plan_limits_test.dart`, `basic_plan_limits_test.dart`, `premium_plan_limits_test.dart`): caps on programs / sessions / exercises and usage counter checks.
- **ProgramsService**: full program + session lifecycle (create, read, update, delete, favorites).
- **SessionsService**: full session update and `SessionApiResponse` consistency (global exercise names are not updated by the RPC — tests focus on parameters).
- **HistoryService**: log creation and history fetch for each session / log type; the records content of a note returned by `createSessionLog` (records, since the last time, AMRAP score, Histogramme des charges, starting objectives) and read again with its note by `fetchSessionLogWithRecords` (« de l'époque », the history error for a note missing or another athlete's).

- **WeeklyGoalService**: the Objectif de la semaine saved, read and kept up to date by the deletions of `ProgramsService`, and the weeks judged on it, finished ones, Jokers, Semaines de suite and Prochaine séance included. A test must pass on any day: it never names a weekday, but places sessions around today and chooses the first weekday it sends (`WeeklyGoalHelper`).

Shared setup lives in `integration/test_setup.dart` (Supabase client with in-memory storage suitable for tests, without platform plugins for PKCE persistence).

## Fixtures

- **test_accounts.dart**: Free / Basic / Premium accounts from `unit-test.env`.
- **test_programs.dart**: programs and sessions (simple, multi-session, mixed types, limit scenarios).
- **test_session_logs.dart**: session logs for history tests (session / exercise IDs from a real `ProgramsService` create).

See `fixtures/README.md` for detailed usage.

## Cleanup

Service tests register targeted cleanup (`addTearDown`, program deletion, etc.). Global helpers remain available via `CleanupHelper` for limit scenarios.

Manual cleanup:

```sql
DELETE FROM programs WHERE user_id = 'USER_ID';
DELETE FROM subscription_limit_events WHERE user_id = 'USER_ID';
```

## Troubleshooting

### Error: "User not found"
- Verify accounts exist in Supabase Auth.
- Align `TEST_*_EMAIL` in `unit-test.env` with real accounts.

### Error: "Missing TEST_* in unit-test.env"
- Ensure `unit-test.env` exists at the project root with all required variables.

### Error: "Subscription not found" / wrong plan
- Rows exist in `subscriptions` with the correct `entitlement_key`.

### Error: "Entitlement not found"
- Rows in `entitlements` with limits consistent with the tests.

### Intermittent failures in parallel
- Run with `--concurrency=1` when multiple suites share the same accounts.

### Other failures
- Migrations and RPC functions up to date; check Supabase logs for SQL errors.

## PostgreSQL error codes (limits)

Tests assert messages such as:

- `LIMIT_EXCEEDED:MAX_PROGRAMS:X/Y`
- `LIMIT_EXCEEDED:MAX_SESSIONS:X/Y`
- `LIMIT_EXCEEDED:MAX_EXERCISES_PER_SESSION:X/Y`

These codes appear in the `PostgrestException` message, not in a separate field.

## Important notes

- Do not use these accounts in production.
- Use a dedicated Supabase project for tests.
- Tests modify the database — do not run against production.
- Service tests are designed to be independent thanks to per-test cleanup.
