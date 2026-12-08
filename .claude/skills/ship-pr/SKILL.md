---
name: ship-pr
description: Land finished work as conventional commits on a feature branch, push it, and open a PR to dev with a manual-checks list.
disable-model-invocation: true
---

# Ship a PR

Run after `/implement` (or any finished change). Repo context lives in `AGENTS.md`; issues are on `Quen71/trainer_backend` (`docs/agents/issue-tracker.md`). This package is consumed by `../trainer` by path: a breaking change to a public service, model or exception must name the matching `trainer` PR.

## 1. Feature branch

The work lands on `<type>/<slug>` cut from `origin/dev` (`feat/enhanced-session-logging`, `fix/refresh-token`). `<type>` is the main Conventional Commit type of the change; `<slug>` is a short kebab-case name for it.

- Already on such a branch → keep it.
- On `dev` or `master` with unpushed commits → `git switch -c <type>/<slug>`, then point the old branch back at its remote: `git branch -f dev origin/dev`. The commits now live only on the feature branch.

Done when `git branch --show-current` is the feature branch and `git log origin/dev..dev` is empty.

## 2. Commits

Rebuild the change as **one commit per logical unit**, each a Conventional Commit `<type>(<scope>): <summary>`. The scope is the service or area touched (`programs`, `sessions`, `history`, `subscriptions`, `auth`, `exceptions`, `models`, `supabase`):

- one `feat` / `fix` / `refactor` per service, carrying its own unit and integration tests;
- `feat(supabase): …` / `fix(supabase): …` for each migration under `supabase/migrations/` or edge function under `supabase/functions/`, kept apart from the Dart code that calls it;
- `test: …` for test-only changes, `build: …` for Flutter / dependency bumps;
- `docs: …` for README, `test/README.md`, ADRs, GLOSSARY.

If the work is already in one commit, split it: create the branch from `origin/dev`, then `git checkout <commit> -- <paths>` per unit and commit. Stage paths explicitly; never stage `.env` or `unit-test.env`. Format only the files in the diff (`git diff --name-only origin/dev -- '*.dart' | xargs fvm dart format`), so unrelated files stay untouched. End each message with `Refs #<issue>` when an issue exists; the PR carries `Closes #<issue>`.

No version bump here: releases happen on `dev` after merge.

Done when `git diff <original-commit> HEAD` is empty (if you split one), every commit subject parses as `<type>(<scope>): <summary>`, and `git status` shows no change of yours left unstaged.

## 3. Validate and push

Run `fvm flutter analyze` and `fvm flutter test test/unit/`. Then the integration suites the change touches (`fvm flutter test test/integration/<area>/`); they hit the Supabase test project through `unit-test.env`, so if that file or the network is missing, say so in the PR instead of skipping silently. A new migration must be applied to the test project before its integration tests mean anything. All green, then `git push -u origin <branch>`.

## 4. Pull request

`gh pr create --base dev`. Title: the change as one Conventional Commit subject. Body: the `/pr` skill template (Summary / Evidence / Merge Danger) with `Closes #<issue>` on the first line, then a **Manual checks** section:

```markdown
## Manual checks

### Supabase (test project)
- [ ] Migration `<file>` applied; <table / RPC / policy> behaves as <expected>
- [ ] <existing data or RPC beside it unchanged>

### Through the app
Run `../trainer` with `fvm flutter run --dart-define-from-file=envs/dev.env`.
- [ ] <Tab> → <Screen>: <what to do, and what should be saved / shown>
- [ ] <Free vs Premium account, when limits or subscriptions are touched>

### Covered by tests only
- <cases the app cannot reach by hand, e.g. quota boundary, error mapping>
```

Derive it from the diff: one Supabase item per migration or edge function, one app item per changed public service method, with the screen that calls it. Merge Danger must state any breaking change to the public API (`lib/trainer_backend.dart` exports) and the order to deploy migrations vs. app. Add a **Notes** section for follow-ups left out on purpose and the linked `trainer` PR.

Done when every migration and changed public method has an item, and every behaviour from the issue's acceptance criteria appears either as a checkbox or under "Covered by tests only".

## 5. Report

Give the PR URL, the commit list, which test suites ran (and which could not), and whether `trainer` needs a matching change.
