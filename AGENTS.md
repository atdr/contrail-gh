# contrail-gh

Runs [contrail](https://github.com/atdr/contrail) on a schedule via GitHub
Actions and commits a flight-emissions log back to the repository. This repo
holds **no logic** — it installs contrail from PyPI at a pinned version and runs
it.
Behaviour questions belong in contrail; this is scaffolding.

## First: work out which repo you are in

This file ships **in the template and in every repo created from it**, so the
rules differ depending on where you have landed. They are close to opposites in
one place, so check before touching anything:

```bash
git remote get-url origin      # owner *and* name: only atdr/contrail-gh is the template
```

Match the owner too. Any repo name is allowed for an instance, so
`octocat/contrail-gh` is a perfectly legal private repo — matching on
`contrail-gh` alone would read it as the template.

**Ask git, not `gh`.** `gh` chooses a repo by remote _name_, ranking `upstream`,
then `github`, above `origin`. In an instance that added the template under
either name, every bare `gh` command — including `gh repo view` — answers for the
**public template** instead. Believing it here is the worst case in this file:
you would read `isTemplate: true`, apply the template's "the CSV is a header row
and nothing else" rule, and truncate someone's real travel history.

The README tells people to name that remote `template` for this reason, but the
naming is not what makes this safe, so don't conclude `gh` is fine here once you
see it. A `remote.<name>.gh-resolved` key — what `gh repo set-default` writes —
overrides remote names outright, and `gh` needs the network and a valid token
besides. The failure modes are what settle it: when git can't answer it exits
non-zero with nothing, which lands you in the fallback below, while `gh` returns
clean, confident JSON about the other repo. On the one decision where being
confidently wrong destroys data, prefer the detector that fails loudly.

|                              | The template (`atdr/contrail-gh`) | An instance (e.g. `octocat/my-contrail`) |
| ---------------------------- | --------------------------------- | ---------------------------------------- |
| Visibility                   | public                            | **private**                              |
| `flight_emissions.csv`       | header row only                   | real flights, and it grows               |
| `flight_emissions.raw.jsonl` | must not exist                    | present once a sync has run              |
| `flighty/`                   | empty of CSVs                     | the owner's exports, committed by hand   |
| `openflights/`               | empty of CSVs                     | the owner's backup, committed by hand    |
| `passport.html`, `passport/` | must not exist                    | committed by the sync, like the CSV      |
| Actions secrets              | none                              | `TRIPIT_ICAL_URL`, `TIM_API_KEY`         |
| Passport publishing          | never: no `PASSPORT_HOSTNAME`     | optional, off until the owner sets it    |
| Purpose                      | the thing people copy             | someone's actual travel record           |

**If there is no `origin` to ask** — a ZIP download, a checkout whose remote is
named something else, the wrong working directory — then assume you are in an
**instance** and touch no data. More than one line in `flight_emissions.csv`
proves it is an instance, but a header-only file proves nothing either way: a
private repo that hasn't run its first sync yet ships the identical header, and
it may already hold a hand-committed export in `flighty/`, which is someone's
entire flying history. Guessing "template" wrongly destroys that; guessing
"instance" wrongly just means being too careful in a public repo.

## If you are in an instance

**The data is the point. Never "clean up" the CSV or the raw log.** They are the
product. Deleting rows, truncating to the header, or removing
`flight_emissions.raw.jsonl` destroys travel history that mostly cannot be
re-fetched — contrail's emissions provider will not price a flight once it has
departed, and the calendar feed only carries recent trips.

- Editing a row by hand is supported and expected: fill in emissions on an
  `unparsed` row, or set `cabin_class_known`, and the next sync picks it up.
- Both files must stay committed, and so does the Passport: `passport.html`,
  or `passport/` when the repository variable `PASSPORT_FORMAT` is `site`. Set
  the format with that variable, never by editing the workflows, which a
  template update overwrites. If they stop
  appearing in commits, check `SYNC_OUTPUTS` in `sync.yml`. The Passport is
  derived from the CSV, so unlike the log it can always be rebuilt.
- The Passport is only rewritten when its content changes. A sync that
  leaves it alone is working as intended, not stuck.
- **Never make this repo public**, and never copy its contents into a public
  one. The CSV is an itinerary; the raw log is worse; the Passport is the same
  itinerary as a page anyone can open; an export in `flighty/` or a backup in
  `openflights/` is the owner's entire flying history in one file.
- Exports in `flighty/` are committed on purpose and are read by every sync.
  Don't tidy them away. Re-exporting is safe — Flighty ids are stable, so a
  re-export re-prices nothing.
- A backup in `openflights/` is committed on purpose too, but only the newest
  is read, since each is the whole account. Don't delete an older one on your
  own initiative; the owner decides. A `DAY OFF?` warning from a sync or a
  `check-instance` dry run is the owner's to resolve: never edit a row's date
  or delete a row to silence it.
- Upgrading contrail means merging the Dependabot pull request that bumps the
  pin in `requirements.txt`. Check
  [contrail's releases](https://github.com/atdr/contrail/releases) for what
  changed first. If the bump fails the surface check, there is nothing to decide
  in your own repo: `atdr/contrail-gh` decides how to react to a release, and
  your repo copies the result. The failed check prints the commands. Copy the
  template's files onto the Dependabot branch once the template pins that
  version, and wait if it does not yet. Then squash merge, as "When contrail
  changes" below explains.
- Pulling template updates is manual and one file at a time; see "Staying up to
  date" in the README. Re-apply your own pin in `requirements.txt` afterwards
  if the template's copy overwrote it.
- The template remote should be called `template`, so that `gh` keeps resolving
  to this repo rather than the public one. Don't rename it to `upstream` or
  `github` — `gh` ranks both above `origin`. If you find one of those names here,
  rename it, and pass `--repo` on every `gh` command until you have.
- `check-template.yml` deliberately does nothing here. Its checks assume a
  header-only CSV and would fail against real data.
- `sync.yml` is the one that _does_ run here. That is the whole point.
- `check-instance.yml` runs in your own repo too, on every pull request: it
  dry-runs the sync against your feed, your exports and your log, so a change is
  known good before it merges rather than the next morning. It also builds the
  Passport, to a temporary path, so an upgrade that breaks it fails there. The
  dry run writes nothing and never prices, so that step isn't given
  `TIM_API_KEY`. The job's last step is, and runs `contrail check`, which prices
  two made up flights to prove the key works: a bad key or no answer from TIM
  fails the pull request, and exit 4, contrail's own fault to fix, only warns.
  It also refuses a pull request that deletes a row, the raw log or an
  export; label the pull request `allow-data-loss` when that is genuinely what
  you mean.
  Dependabot's pull requests read Dependabot secrets only, so add
  `TRIPIT_ICAL_URL` and `TIM_API_KEY` there too (Settings → Secrets and
  variables → Dependabot). A step in `check-instance.yml` fails a Dependabot run
  that cannot read the first when the log holds a `tripit_ical` row, or the
  second when it holds a flight TIM priced, rather than passing without having
  tried either. A log with no such row gets a notice and carries on.

## If you are in the template

**`atdr/contrail-gh` must never hold flight data**, because it is public. In the
template, and only there, `flight_emissions.csv` is the header row and nothing
else, `flight_emissions.raw.jsonl`, `passport.html` and `passport/` must not
exist, and `flighty/` and `openflights/` must hold no CSV. `check-template.yml`
enforces all of it (the Passport as any HTML file, since `--output` can name it
anything, plus the `passport/` folder and any `data.json`, which holds a site's
itinerary and is not HTML) and is gated to `atdr/contrail-gh` by repository
name, so it does nothing in a repo created from the template — where every one
of those files is the point.

The export directories are the sharpest of them. A Flighty export or an
OpenFlights backup is an entire travel history in one file, and unlike the log
it is a file someone puts there by hand, so nothing else would catch it. It is
checked twice — the tree, and every commit, since removing an export in a later
commit leaves it in the history of a public repo. Both run after a push, so
they are a backstop: an export that reaches a public branch should be assumed
disclosed, not merely caught.

**The header must match the contrail version `requirements.txt` pins** — the
pinned version, not contrail's `main`. Regenerate it after installing that
version:

```bash
python -c 'from contrail.storage.local_csv import CSV_FIELDS; print(",".join(CSV_FIELDS))' \
  > flight_emissions.csv
```

If a schema change hasn't been released yet, regenerate the header in the same
change that bumps the pin — not before, or the template ships a header no
released contrail writes.

**The workflows are guarded by repository name, and every guard is
load-bearing:**

| Workflow               | Guard                                                   | Runs in               |
| ---------------------- | ------------------------------------------------------- | --------------------- |
| `check-template.yml`   | `if: github.repository == 'atdr/contrail-gh'`           | the template only     |
| `tag-pin.yml`          | the template guard, on `main` only                      | the template only     |
| `pin-bump.yml`         | the template guard, plus Dependabot as author and actor | the template only     |
| `checks.yml`           | the template guard, on every job                        | the template only     |
| `pull-request.yml`     | the template guard, on every job                        | the template only     |
| `auto-merge.yml`       | the template guard, on every job                        | the template only     |
| `sync.yml`             | `if: github.repository != 'atdr/contrail-gh'`           | instances only        |
| `check-instance.yml`   | `if: github.repository != 'atdr/contrail-gh'`           | instances only        |
| `publish-passport.yml` | the instance guard, plus `vars.PASSPORT_HOSTNAME != ''` | instances that opt in |
| `markdown.yml`         | none — it is `workflow_call` only                       | wherever it is called |
| `surface-check.yml`    | none — it is `workflow_call` only                       | wherever it is called |

Removing one produces a workflow that fails forever in the wrong repo: the
template checks assume a header-only CSV and would fail against real data, the
sync and the pull request check have no secrets and nothing to log in
`atdr/contrail-gh`, `tag-pin.yml` tags contrail-gh's own history, which an
instance has no business doing to itself, and `pin-bump.yml` needs an App that
only `atdr/contrail-gh` has. The guarded ones key off the
repository name, so an instance is simply "not the template" — no per-user
configuration needed.

`publish-passport.yml` is the one exception to that last point, on purpose. It
deploys the Passport to Cloudflare, which most instances never set up, so it
also waits for an owner to set the `PASSPORT_HOSTNAME` repository variable. Keep
both halves of its guard: without the variable check, every instance that never
opted in fails after every sync for want of a token. The job never runs in
`atdr/contrail-gh`, so `check-template.yml` checks both halves statically, along
with the Worker settings that keep the page private. `atdr/contrail-gh` must
never set that variable. The setup is in the README, under "Publishing the
Passport".

`checks.yml` (atdr's conventions check), `pull-request.yml` (conventional
commit types for every commit and the PR title) and `auto-merge.yml` (switches
on auto-merge for Dependabot's patch and minor bumps) come from
[atdr/github-boilerplate](https://github.com/atdr/github-boilerplate), pinned by
tag. They hold atdr's rules for `atdr/contrail-gh`, not rules for your own repo,
so every job in all three carries the template guard, gate included, and
`check-template.yml` fails if one loses it. The `main` ruleset in
`atdr/contrail-gh` requires their two gates, `checks gate` and
`pull-request gate`.

`markdown.yml` and `surface-check.yml` are the exception, and deliberately so:
neither carries a guard because neither ever triggers on its own.
`check-template.yml` and `check-instance.yml` each call them behind their own
guard, so they run in `atdr/contrail-gh` and in every repo created from the
template, from one definition each. That is the point — a check defined twice
is a check that drifts.

`check-instance.yml` is the one `atdr/contrail-gh` can never try out, because
its guard skips it there on every run. `check-template.yml` compensates with a
static check: the file must exist, must still carry that guard, and must declare
every `_URL` / `_PATH` environment variable `sync.yml` declares — or the pull
request check inspects a different set of sources than the sync reads.
`TIM_API_KEY` stays out of the dry run step, which never prices. It goes to the
Dependabot guard and to the last step, `contrail check`, and
`check-template.yml` runs that step's script against a stand-in for contrail to
prove that a bad key fails the job and exit 4 only warns.

The call to `markdown.yml` from `check-instance.yml` has the same blind spot,
and `check-template.yml` checks it the same way: `markdown.yml` must exist, both
workflows must still call it, and the files it reads
(`.markdownlint-cli2.yaml`, `.mdformat.toml`, `requirements-dev.txt`) must be
present. Without that last group an instance can pull the workflow alone and
lint against markdownlint's defaults, or fail outright with no mdformat to
install.

It is triggered by `pull_request` alone. A `workflow_dispatch` run would carry
the same name while checking less — the data-loss steps have no base commit to
compare against outside a pull request, and skip.

**Every edit here lands in someone's private repo later**, including this file.
Writing instructions that "still make sense there" is necessary and not
sufficient: words like _here_, _this repo_ and _this directory_ rebind to
wherever the file is being read, so a correctly scoped heading can still sit
above a directive that inverts. Name the repo — `atdr/contrail-gh`, or "your own
repo" — rather than pointing at it.

Before editing any Markdown here, read
[`.claude/skills/two-audience-docs`](.claude/skills/two-audience-docs/SKILL.md).

## True in both

**The version pin is deliberate.** `requirements.txt` pins an exact `contrails`
version and must never track `main` or a floor: a change upstream would
otherwise reach every instance unannounced. Bumping is still opt-in — Dependabot
(`.github/dependabot.yml`) only ever proposes the pull request; merging it is
the deliberate step, and it's also why the README tells people to re-apply
their own pin after pulling template updates.

`requirements.txt` is the only place that version is decided. `sync.yml`,
`check-instance.yml` and `check-template.yml` all install from it rather than
repeating it. The docs quote it back to the reader too, and so do the issue
templates in `.github/ISSUE_TEMPLATE/`, so bumping it means updating any doc or
template that spells the version out — in `atdr/contrail-gh`
`check-template.yml` fails the build if one disagrees, since a stale quote sends
people to a release this template doesn't install. `scripts/pin-quoting-files.sh`
is the one list of files that check reads, and in `atdr/contrail-gh` alone
`pin-bump.yml` rewrites from the same list. Write
`contrails==X.Y.Z` where you mean the pin in general; only a real version is
checked.

**`SYNC_OUTPUTS` in `sync.yml` must cover every file contrail writes.** The job
that syncs hands the job that commits only what that list names, and
`ghcommit-action` commits only what it names. Today: `flight_emissions.csv`, `flight_emissions.raw.jsonl`,
`last_checked.txt`, `passport.html`, and `passport/` for the site format. A new
output that isn't listed is silently lost on every run.

**Third party actions are pinned to a commit.** Every `uses:` outside
`actions/*` and `atdr/github-boilerplate` is a full 40 character SHA with the
version it was resolved from in a trailing `# vX.Y.Z` comment, because a tag can
be moved and `sync.yml` runs with a write token on a repo holding an itinerary.
Dependabot's `github-actions` ecosystem keeps the SHA and the comment in step.
`sync.yml` also holds a `concurrency` group with `cancel-in-progress: false`: two
syncs at once would both write the log, and a cancelled one loses figures TIM
will not price again. In `atdr/contrail-gh`, `check-template.yml` fails the
build if either is lost.

**`last_checked.txt` is load-bearing.** GitHub documents that it disables a
public repository's scheduled workflows after 60 days of no repository activity.
It says nothing either way about private ones, which is what a repo created from
`atdr/contrail-gh` must be, so the marker stays as a cheap guard: a quiet stretch
of travel reaches 60 days easily with no new flights to commit. `sync.yml`
rewrites it only once the date it holds is more than 30 days old, so a sync with
nothing new commits nothing. The step still runs when the sync fails, and the
commit job then commits the marker alone, so a sync that fails every day
keeps its schedule. Don't remove it, and don't go back to writing it on every
run. In `atdr/contrail-gh`, `check-template.yml` fails the build if any part
of that is lost.

**`sync.yml` is two jobs, and only `commit` can write.** `sync` installs and runs
contrail with a read-only token, because an install runs whatever contrail and
its dependencies ship. `commit` holds `permissions: contents: write`, which it
needs or its commit 403s, so it must never install anything or run a file the
first job hands it. The workflow's own `permissions` stay `{}`, so a job added
later gets no write access by accident. `commit` checks out the commit `sync`
read, not the branch tip, so GitHub refuses the commit if the branch has moved:
a late re-run can't put an old log over a newer one.

**Every workflow is named after its own file**, and the description goes on the
job. GitHub labels a check `<workflow name> / <job name>` and never shows the
filename, so a workflow named for what it does leaves a reader guessing which of
the workflow files to open — `check-template / template contract` names both. A
workflow reached through `workflow_call` adds a third segment, the calling job's:
`check-template / markdown / lint`. In `atdr/contrail-gh`, `check-template.yml`
fails the build when a workflow's name and its filename disagree; the job names
are a convention it does not check.

**Every job that can carry `timeout-minutes` sets one.** GitHub's default is six
hours, and the failure that matters here is a stall rather than an error: a
`pip` fetch hangs instead of failing. The Markdown job used to be the worst of
these, sitting silent for exactly 301 seconds whenever `npx` refetched Prettier
and npm's 300s `fetch-timeout` expired, against a clean run of twelve. Moving
that job to mdformat, installed from `requirements-dev.txt`, ended the recurring
five minutes; a timeout still bounds the fetch that never recovers, which is all
a timeout can do. Every job allows ten minutes except `sync.yml`, which allows
sixty, and that one is deliberately generous — a sync killed mid-run commits
nothing, so every emissions figure it had already fetched is lost, and TIM will
not price a flight once it has departed. In a repo created from
`atdr/contrail-gh` a hung job also spends metered Actions minutes, which the
public `atdr/contrail-gh` never pays. The setting cannot go on a job that calls
`markdown.yml` — a job with `uses:` takes no `timeout-minutes` — so it lives on
the job inside `markdown.yml`, which covers both callers.

**Markdown is formatted, not hand-aligned.** mdformat owns table padding and
whitespace, markdownlint-cli2 owns line length and the rest, and
`markdown.yml` runs both on every pull request. Run
`pip install -r requirements-dev.txt && mdformat .` rather than lining a table
up by hand. Prose wraps at 80, except `README.md`, which wraps at 100 and says
so in a `markdownlint-configure-file` comment at its foot — a per-file override
only markdownlint honours, which is one reason both tools are still here.
`CLAUDE.md` is excluded from both because it is a symlink to this file.

mdformat needs Python 3.13, because `.mdformat.toml` sets `exclude` and that key
errors below it. `markdown.yml` pins that version. It also needs its plugins:
without `mdformat-gfm` every padded table is reflowed into unpadded pipes, and
without `mdformat-frontmatter` the YAML block at the top of a skill file is
rewritten into a horizontal rule and a heading. Both are pinned in
`requirements-dev.txt`, which says so.

The same config files exist in `atdr/contrail`, as copies. Three repositories
cannot share one, so a rule changed in either place has to be changed in the
other or they start disagreeing about what correct Markdown is.

## When contrail changes

[contrail's docs/contrail-gh.md](https://github.com/atdr/contrail/blob/main/docs/contrail-gh.md)
lists what a schema or output change upstream obliges in `atdr/contrail-gh`:
bump the pin, regenerate the header and `contrail-surface.json`, and check the
README still describes what a sync produces.

**Squash merge a pin-bump pull request**, in `atdr/contrail-gh` and in your own
repo alike. The Dependabot bump and the changes it obliges (the header,
`contrail-surface.json`, the pin quoted in the docs, any scaffolding) are one
change: the surface and template checks fail on the bump alone and on the
reactions alone, so no ordering of separate commits keeps every commit on
`main` green. Push the reactions to Dependabot's branch as ordinary commits for
review, then squash. GitHub credits every other commit author with a
`Co-authored-by` trailer, so Dependabot stays attributed. In
`atdr/contrail-gh`, `tag-pin.yml` then tags `main` with the new version if the
bump is minor or major: straight after a merge made by a person, or on its next
daily run after one made by auto-merge, which starts no workflows.

Once anything is pushed to that branch, never comment `@dependabot rebase` or
`@dependabot recreate` on the pull request: Dependabot rebuilds the branch from
scratch and drops the pushed commits.

### The mechanical reactions are committed for you, in `atdr/contrail-gh` only

`pin-bump.yml` runs on Dependabot's pin-bump pull requests in
`atdr/contrail-gh`. It installs the new pin and commits two reactions to
Dependabot's branch: every `contrails==X.Y.Z` quoted in the Markdown and the
issue templates, and the header of `flight_emissions.csv`. For a patch release
that is usually the whole reaction, so the pull request goes green on its own
and only needs reviewing and squashing.

It never writes `contrail-surface.json`. That file is what fails the `surface`
check when a release adds an importer, a registry id or a subcommand, and the
failure is what makes a person read the guidance and decide what the template
owes. When the surface differs, the workflow comments the diff and the
regenerated file on the pull request instead. Make the reactions the guidance
calls for, then commit that file last.

Its own commit counts as "anything pushed to that branch" above, so the same
rule applies from the moment it lands.

It commits with a GitHub App rather than `GITHUB_TOKEN`, because a push made
with `GITHUB_TOKEN` starts no workflow runs and would leave the checks red on
Dependabot's commit. Setting it up in `atdr/contrail-gh`, once:

1. Create a GitHub App owned by the account that owns `atdr/contrail-gh`, with
   the webhook off and one repository permission, Contents: read and write.
2. Install it on `atdr/contrail-gh` alone.
3. Generate a private key, then add two **Dependabot** secrets (Settings →
   Secrets and variables → Dependabot, not Actions, since a run Dependabot
   triggers can read no other kind): `PIN_BUMP_APP_CLIENT_ID` with the App's
   client ID, and `PIN_BUMP_APP_PRIVATE_KEY` with the whole `.pem`.

Without the secrets, the workflow fails at minting a token. Nothing is
committed and the bump can still be finished by hand.

### Copilot is briefed for the judgment half

`.github/instructions/pin-bump.instructions.md` tells Copilot code review what
to say on a pull request that changes the pin: map each surface change to its
row in contrail's `docs/contrail-gh.md`, name the reactions `atdr/contrail-gh`
owes and which are already on the branch, and, in a repo created from the
template, point at the template's matching pin-bump pull request or `vX.Y.Z` tag
and "Staying up to date" in the README. It only advises. Nothing writes to the
branch, and no secret is involved. Review is requested by a repository ruleset
or by hand; `pin-bump.yml` does not request it. Keep the file in step with the
table and with the `GUIDANCE` text in `surface-check.yml`.

Its `applyTo` names three files because Copilot code review
[skips `requirements.txt`](https://docs.github.com/en/copilot/reference/review-excluded-files)
by default, so that name alone would never bring the brief in:

- `.github/ISSUE_TEMPLATE/bug_report.yml` quotes the pin, and `pin-bump.yml`
  updates it on every bump in `atdr/contrail-gh`. It changes for little else.
- `contrail-surface.json` changes when a release changes the surface, in
  `atdr/contrail-gh` and in a repo that copies the result.
- `requirements.txt` counts only where a Copilot dependency scan is on (Settings
  → Copilot → Code review). GitHub's docs say Copilot can then review it. That
  is untested, and so is whether the brief then applies.

So Dependabot's own commit, which changes `requirements.txt` alone, gets no
review by default. In `atdr/contrail-gh`, request one after `pin-bump.yml` has
pushed. In a repo created from the template there is nothing to review until the
template's files are copied in.

Agent Merge is a separate Copilot feature that acts on a failed check. In a repo
created from the template it has followed the `surface` check's message, copied
the template's files and pushed them. GitHub then held the checks on that push
until a person approved them.
