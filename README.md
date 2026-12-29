# contrail-gh

A GitHub Actions setup that runs [contrail](https://github.com/atdr/contrail) on a schedule and
keeps a log of your flight emissions in your own private repo.

Every day it reads your TripIt calendar feed (and any Flighty export or OpenFlights backup you
add), prices any new flights using Google's
[Travel Impact Model](https://travelimpactmodel.org/about-tim), and commits the results back:
the log in `flight_emissions.csv`, every raw emissions answer behind it, and a Passport, an
interactive dashboard of your flying. No server, no machine to maintain.

Your flight history and your API keys stay in **your** repo. This template contains no data and
no secrets, and contrail itself is installed from PyPI at a pinned version.

## Setup

### 1. Create your own repo from this template

Click **Use this template → Create a new repository**, then:

- **Name it `my-contrail`.** Any name works, but the docs, the issue tracker and
  `AGENTS.md` all use `my-contrail` as the example — so if you're `octocat`, you'll
  end up with `octocat/my-contrail` and everything you read will line up.
- **Set it to Private.** This is the important one.

Your flight history is personal, and **your new repo** will accumulate all of it — every route and
date you fly, plus the raw provider responses behind each figure. A repo created from a template
can be private even though the template is public; that's different from forking, where a fork of
a public repo is forced public.

Don't fork this repo, and don't copy the files by hand. "Use this template" is what gives you a
repo you can keep private.

### 2. Add your secrets — do this first

**Secrets do not carry over from a template.** Your new repo has none, and the first scheduled run
will fail without them.

Go to **Settings → Secrets and variables → Actions → New repository secret** and add both:

#### `TRIPIT_ICAL_URL`

TripIt → profile icon → Settings → enable Calendar Sync if needed → Calendar Feed.

**Treat this as a password.** Anyone holding it can read your itineraries.

#### `TIM_API_KEY`

[console.cloud.google.com](https://console.cloud.google.com) → create or pick a project → APIs &
Services → Library → search "Travel Impact Model API" → Enable → Credentials → Create Credentials →
API key.

Free, no billing required. Restricting the key to just that API is recommended.

#### Both again, as Dependabot secrets

Add `TRIPIT_ICAL_URL` and `TIM_API_KEY` a second time under **Settings → Secrets and variables →
Dependabot**, with the same values. GitHub gives a run that Dependabot triggers its Dependabot
secrets and none of your Actions secrets, so without these copies the check on a contrail upgrade
can neither read your feed nor try your key. See "Upgrading contrail" below. If you have never used
a TripIt feed, you can skip `TRIPIT_ICAL_URL`: the check only needs it once your log holds flights
that came from TripIt.

### 3. Run it once by hand

Go to the **Actions** tab → **sync** → **Run workflow**.

(If you don't see the button, check that `.github/workflows/sync.yml` is on your repo's default
branch — that's what makes it appear.)

That first run is your backfill: it reads your whole TripIt feed at once. Expect most of it to
come back as `typical_route_average` rather than `exact` — see below.

After that it runs itself, twice a day.

### 4. Optional: add a Flighty export

If you use [Flighty](https://flightyapp.com), export your history (Settings → Export → Export as
CSV) and commit the file to `flighty/`. The next sync picks it up.

It's worth doing for two reasons. A TripIt feed only carries recent and upcoming trips, while an
export is your whole flying history — so this is how you backfill years at once. And the export is
the only source that records **the cabin you actually flew**; without it every row assumes economy,
which understates a long-haul business seat by roughly four times.

Your TripIt feed still owns any flight both describe. The export fills in blanks and leaves its own
key in `also_seen_as`, the column that joins a row back to the seat, PNR and tail number that only
Flighty holds. Keep the `FlightyExport-YYYY-MM-DD.csv` name: multiple exports are read newest
first, and the newest wins where two disagree.

Skip this entirely and nothing breaks — an empty `flighty/` is an ordinary state, and the sync runs
on TripIt alone. See [`flighty/README.md`](flighty/README.md) for the detail.

### 5. Optional: add an OpenFlights backup

If you logged flights in [OpenFlights](https://openflights.org), often for years before anything
else, back them up (Settings → Backup to CSV) and commit the file to `openflights/`. The next sync
picks it up. Only the newest backup is read, so replace the old file when you take a new one.

Everything in a backup was typed by hand, so it ranks last: TripIt and Flighty own any flight they
also have, and the backup only fills in blanks. A departure just after midnight is easily entered
under the day before, and contrail warns when a flight looks one day off another source's. Adding
the backup in a pull request lets `check-instance` show those warnings before anything is written.
See [`openflights/README.md`](openflights/README.md) for the detail.

## What you get

`flight_emissions.csv`, committed back to your repo after every run: one row per flight, sorted
by date, with **`emissions_kg_actual`** as the per-flight figure.

Alongside it, `flight_emissions.raw.jsonl` keeps every response the emissions API
gave in full — the well-to-tank/tank-to-wake split, load factors, distance, data
provenance. TIM refuses to price a flight once it has departed, so whatever isn't
captured while a flight is upcoming is gone for good. It only records an answer
when it differs from the last one, so it grows when something changes, not daily.

There's deliberately no running-total column — the file is a record of your flights, not an
analysis of them, so nothing in it goes stale when you edit a row and a backfilled old flight
doesn't rewrite every row after it. The workflow log prints the current total on every run, and
this gets it from the file:

```bash
awk -F, 'NR==1{for(i=1;i<=NF;i++)if($i=="emissions_kg_actual")c=i;next} $c!=""{t+=$c} END{printf "%.1f kg CO2e\n",t}' flight_emissions.csv
```

Also `last_checked.txt`, a timestamp the sync rewrites once the one it holds is more than 30 days
old, so about once a month, and even on a day the sync fails. It guards the schedule: GitHub
documents that a public repository's scheduled workflows are disabled after 60 days with no
repository activity, and says nothing either way about private ones like yours. A quiet stretch of
travel could easily mean no new flights to commit for that long, and the marker costs about twelve
small commits a year.

And `passport.html`, the same log as an interactive dashboard, or a `passport/` folder if you
publish it as a site; see [Passport](#passport) below.

Full column reference is in [contrail's README](https://github.com/atdr/contrail#csv-columns).

A release that adds a column adds it to your existing log on the next sync. Older rows stay blank
there until a source states a value; nothing is re-priced to fill it.

## Passport

`contrail passport` turns your log into an interactive emissions dashboard, one self-contained HTML
file. Every sync keeps `passport.html` in your repo up to date, committed alongside the CSV: clone
or download your repo and open it in a browser. GitHub shows an HTML file's source rather than the
page, so it has to be opened locally, unless you publish it to a private address of your own; see
[Publishing the Passport](#publishing-the-passport).

It is rebuilt when something on it would change: a new or corrected flight, a flight departing, a
contrail upgrade. Otherwise it is left alone, so it doesn't add a copy to your history every day. A
sync skips it while your log has no flights yet. `check-instance.yml` builds one on every pull
request too, without writing it, so a contrail upgrade that breaks the Passport fails there first.

It holds the same itinerary as the CSV, which is one more reason your repo must stay private.
`atdr/contrail-gh` is public and never carries one: there, `check-template.yml` fails if any HTML
file, a `passport/` folder or a `data.json` is ever committed.

To build one yourself, from a clone of your repo:

```bash
pip install -r requirements.txt
contrail passport --open
```

See [contrail's README](https://github.com/atdr/contrail#passport) for the options.

### Publishing the Passport

Optional, and off unless you switch it on. `publish-passport.yml` can deploy your `passport.html`
after every sync to a hostname you own, say `passport.example.com`, served by a Cloudflare Worker
and visible only to you through Cloudflare Access. It needs a domain on Cloudflare and a Zero Trust
team, both free at this scale. A paid GitHub plan helps but isn't required: see step 4.

Weigh this first: it puts a second copy of your itinerary on Cloudflare, and that copy is private
only for as long as your Access policy is right. Nothing in GitHub would tell you if it stopped
being. Opening the file locally has no such risk.

The workflow does nothing until you set the `PASSPORT_HOSTNAME` variable in your own repo, so do
that last, in this order:

1. **Put Access in front of the hostname first.** In Zero Trust, add a self-hosted application for
   `passport.example.com` with a policy that allows only you. Step 2 creates the DNS record, and
   without Access the page is public from that moment.

2. **Create the Worker and attach the hostname, once, by hand.** The workflow's token can do
   neither: it is limited to one existing Worker, and it never touches routes or domains. So deploy
   a placeholder from your own machine, outside any clone of your repo, with your own hostname in
   place of `passport.example.com`. Wrangler needs Node 22 or later:

   ```bash
   mkdir -p ~/passport-bootstrap/site && cd ~/passport-bootstrap
   echo '<p>placeholder</p>' > site/index.html
   cat > wrangler.json <<'EOF'
   { "name": "passport", "compatibility_date": "2026-10-01",
     "assets": { "directory": "./site" }, "workers_dev": false, "preview_urls": false,
     "routes": [{ "pattern": "passport.example.com", "custom_domain": true }] }
   EOF
   npx wrangler@4.145.0 login
   npx wrangler@4.145.0 deploy
   npx wrangler@4.145.0 logout
   ```

   Open `https://passport.example.com` in a private window: it should show the Access login, not
   the placeholder. The directory has served its purpose after that.

3. **Create an account API token** (Manage Account → Account API tokens → Create Token → Custom)
   with one permission, **Individual Workers Editor**, on the Worker from step 2 only, and an
   expiry.

   That is all the deploy needs: it uploads a new version and deploys it, which never changes the
   Worker's routes or domains, so no zone permission is involved. Cloudflare's API has no OIDC
   login for GitHub Actions, so a long-lived token is unavoidable, but a leaked one can only rewrite
   that one Worker, still behind your Access policy. It can't touch anything else in the zone or
   the account.

4. **Store it in an environment limited to `main`**, not as a repository secret, so a workflow on
   any other branch can't read it. Replace `octocat/my-contrail` with your own repo:

   ```bash
   gh api -X PUT repos/octocat/my-contrail/environments/cloudflare --input - \
     <<< '{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}'
   gh api -X POST repos/octocat/my-contrail/environments/cloudflare/deployment-branch-policies \
     -f name=main -f type=branch
   gh secret set CLOUDFLARE_API_TOKEN --env cloudflare -R octocat/my-contrail
   gh secret set CLOUDFLARE_ACCOUNT_ID --env cloudflare -R octocat/my-contrail
   ```

   **On GitHub Free** there are no environments in private repos; they need Pro, Team or
   Enterprise on the account that owns your repo. Use repository secrets instead, and tell the
   workflow not to ask for the environment:

   ```bash
   gh secret set CLOUDFLARE_API_TOKEN -R octocat/my-contrail
   gh secret set CLOUDFLARE_ACCOUNT_ID -R octocat/my-contrail
   gh variable set PASSPORT_NO_ENVIRONMENT -R octocat/my-contrail --body true
   ```

   What that gives up: a workflow on any branch of your repo can read a repository secret, so
   anyone able to push a branch could take the token. In a private repo only you have created
   that's you and anyone you've added; Dependabot runs and pull requests from forks don't get
   repository secrets. Since the token can only rewrite the one Worker, the extra exposure is
   small.

5. **Switch it on** with the variables, then run the workflow once by hand:

   ```bash
   gh variable set PASSPORT_HOSTNAME -R octocat/my-contrail --body passport.example.com
   gh variable set PASSPORT_WORKER -R octocat/my-contrail --body passport  # only if not "passport"
   gh workflow run publish-passport.yml -R octocat/my-contrail
   ```

From then on it redeploys after every sync and whenever you merge a change to the Passport.
Before the token expires, roll it and set the secret again. To switch publishing off, delete
`PASSPORT_HOSTNAME`; the page stays up until you delete the Worker too.

`atdr/contrail-gh` itself never sets the variable: it is public and has no Passport to publish.

#### Publishing as a site folder

Optional, and only worth it once the Passport is published. By default a sync writes one
self-contained `passport.html`, about 800 KB, and every change replaces all of it. contrail's site
format writes the same page as a `passport/` folder instead: `index.html`, `data.json` holding your
itinerary, and the scripts, styles and map under `assets/`. A browser caches the assets, so a
visit after a sync downloads only the data that moved.

The cost is that a site can't be opened from disk: the page fetches `data.json`, which browsers
refuse for a local file. To look at it without publishing, serve the folder from a clone with
`python3 -m http.server --bind 127.0.0.1 -d passport`.

The workflows support both formats, chosen by one repository variable, so nothing in
`.github/workflows/` needs editing and template updates keep pulling cleanly:

1. **Set the format.**

   ```bash
   gh variable set PASSPORT_FORMAT -R octocat/my-contrail --body site
   ```

   `sync.yml` builds `passport/` and commits it, `publish-passport.yml` deploys the folder to the
   same Worker, and `check-instance.yml` builds a site on every pull request. The Worker serves
   the folder from the same origin, which is all the page's Content-Security-Policy allows, and
   Access guards every file in it, `data.json` included.

2. **Run the sync once by hand**, so the folder exists before the next deploy:
   `gh workflow run sync.yml -R octocat/my-contrail`. Until it lands, the deploy finds no
   `passport/index.html` and leaves the page already live in place.

3. **Delete the old page** in a pull request: `git rm passport.html`. Nothing writes it any more,
   so left behind it would sit in your repo going stale.

The workflows read the default folder name only, so leave `PASSPORT_OUTPUT` unset. To go back,
delete the variable, run the sync, and `git rm -r passport/`.

## Changed and cancelled flights

While a flight hasn't departed, contrail keeps it up to date: a retimed or
rerouted flight is corrected, and it is re-priced on every run, since the exact
figure depends on the aircraft and short-haul equipment changes right up to
departure.

If an upcoming flight disappears from the feed it is marked `cancelled` in the
`status` column rather than deleted. Its emissions figures are kept — TIM will
never price a past flight again — but it stops counting toward your total. If it
comes back, so does the row.

A valid but empty TripIt calendar is read as empty, not as an error, which is
what lets you cancel your last trip: the upcoming flights it no longer lists
are marked `cancelled`, at most two per run. If it would cancel more, the sync
fails, writes nothing and says so in the Sync step's log, because a calendar
that is wrongly empty looks the same. Once you are sure those flights really
were called off, go to the **Actions** tab → **sync** → **Run workflow**, tick
**Let an empty calendar cancel more than two upcoming flights** and run it. That
box is the only way `sync.yml` passes contrail's `--force`, and the scheduled
runs never tick it. A calendar that can't be read at all, such as a revoked feed
URL, still fails the run, and ticking the box doesn't change that.

From the day after departure a row is frozen and only you can change it.

## Timing your syncs

You don't need to. Every upcoming flight is re-priced on every run, so the daily
sync already captures the best figure available before departure.

Scheduling a run _just_ before takeoff, to catch a last-minute aircraft change,
is unlikely to help: TIM's responses carry a dataset stamp (the `+dated` part of
`model_version`) that doesn't move daily, which suggests a late call returns what
the morning's call returned. And GitHub's scheduler is best-effort — routinely
delayed, occasionally skipped — so a precise time isn't available anyway.

## Exact vs. route-average emissions

The Travel Impact Model returns exact, flight-specific numbers **only for flights that haven't
departed yet**. That's how Google's API works, not a contrail limitation.

So contrail uses both: it asks for the exact figure first, and falls back to a route/market
average for anything that has already flown. The `emissions_source` column records which one each
row used.

The practical consequence: **running daily is the point.** Each upcoming flight gets its exact
number locked in before it departs. Anything first seen after it flew — your initial backfill,
mostly — keeps the route average permanently.

## Schedule

`sync.yml` runs twice a day, at **15:37 UTC** and **03:37 UTC**. That's UTC year-round; it does not
shift with BST or any other DST.

**Scheduled runs are often hours late, and that is normal.** GitHub treats a schedule as best
effort, and on a private repo a run can start several hours after its slot. A commit that turns up
late in the day, or the next morning, does not mean your setup is broken. Moving the time doesn't
help either: an off-peak slot has been measured no faster. Look at the Actions tab before you
suspect anything: a run that is queued or running is still on its way.

The second run is a backstop. TIM won't price a flight after it departs, so the thing to avoid is a
long gap between runs, and a run late enough to slip past midnight UTC can leave a whole day
without one. A second run costs a minute or two, and changes nothing that hasn't changed, so a run
with nothing new commits nothing; `last_checked.txt` adds about one small commit a month. The `:37`
minute only keeps the runs off the top of the hour. Change the `cron:` lines if you'd rather they
ran at other times, and keep the two about twelve hours apart. `sync.yml` also allows only one
sync at a time, so a late run and the next one queue rather than overlap.

## Upgrading contrail

`requirements.txt` pins a contrail release, and `sync.yml`, `check-instance.yml` and
`check-template.yml` all install from it:

```text
contrails==0.14.0
```

It's pinned to an exact version rather than tracking `main` so a change upstream can never
surprise a working setup. See [contrail's releases](https://github.com/atdr/contrail/releases)
for what's changed.

Dependabot (`.github/dependabot.yml`) watches this file and opens a pull request when a newer
version is out. Merging it is still your deliberate step — and because it's an ordinary pull
request, `check-instance.yml` dry-runs it against your own feed and your own log first, the same
as any other change.

That check can only read your TripIt feed and try your TIM key if you added `TRIPIT_ICAL_URL` and
`TIM_API_KEY` as **Dependabot** secrets too (Settings → Secrets and variables → Dependabot, setup
step 2). Dependabot's runs can't see Actions secrets. When one is missing and
`flight_emissions.csv` shows you use it, `check-instance.yml` fails with a message naming the secret
rather than passing on less than it looks like. For the feed that means a flight whose `source` is
`tripit_ical`, and for the key a flight TIM has priced. A log with neither gets a notice instead and
the run continues. The same run also lists the importers it read, so its log shows which sources
were covered.

If the `surface` check fails on that pull request, the release added or removed something the
workflows need to know about. You don't have to work out what: the template makes that change, and
you copy it. The failed check's log has the commands, and tells you to wait if the template hasn't
caught up yet.

If you have a paid GitHub Copilot plan, Copilot can do the copying. Click **Watch and fix** in the
pull request's merge box and choose **Fix failed Actions workflows**. GitHub calls this
[Agent Merge](https://docs.github.com/en/copilot/how-tos/copilot-on-github/use-copilot-agents/watch-and-fix-pull-requests).
It follows the commands in the failed check's log and pushes the result to the pull request. GitHub
may hold the checks on that push until you click **Approve and run workflows**, so look through the
changes first. Merging is still up to you.

Copilot code review is a separate feature. By default it skips a pull request that changes only
`requirements.txt`, which is what Dependabot opens in your own repo. Its review then says it
couldn't review any files. That is expected, and nothing is wrong with the pull request.

## Checking a change before you merge it

Bumping the pin, adding an export, editing the workflow — those are the changes that can
break a sync, and the scheduled run only tells you the next morning, once they've landed.
So `check-instance.yml` runs on every pull request in **your own repo** and does the sync
in advance:

```bash
contrail sync --csv-path flight_emissions.csv --dry-run
```

It installs whatever version your branch's `requirements.txt` pins, reads your feed and your
exports, reconciles them against the log you already have, and prints what a real sync
would do — new flights, matches across sources, anything it couldn't parse. A broken feed
URL, an export contrail can't read, or a pin bumped across a change that doesn't suit
your data all fail the pull request instead of the next morning's run.

Two things the dry run deliberately does not do:

- **It never writes.** `--dry-run` makes no changes, and the workflow checks that
  afterwards. Running it against your real log is safe.
- **It never prices your flights,** so that step isn't given `TIM_API_KEY`.

So the job ends by running `contrail check`, which asks TIM to price two made up flights with your
key. It sends TIM nothing from your log and writes nothing. A rejected or missing key, or no answer
from TIM, fails the pull request. If TIM accepts the key but answers in a way contrail didn't
expect, that is contrail's to fix, so you get a warning and the check still passes. The command
arrived in contrail 0.11.0, so with an older pin in your own repo's `requirements.txt` you get a
warning that the key was not checked.

It also refuses a pull request that **deletes flight data** — a row gone from
`flight_emissions.csv`, a deleted `flight_emissions.raw.jsonl`, or a deleted export in
`flighty/` or `openflights/`. Editing a row in place is fine and expected; deleting one throws
away a figure that usually can't be fetched again. When a deletion really is what you mean, add
the label `allow-data-loss` to the pull request.

The job is skipped in `atdr/contrail-gh`, which has no feed, no secrets and no log to
check.

## Staying up to date

This repo was created from the [atdr/contrail-gh](https://github.com/atdr/contrail-gh)
template. Unlike a fork, it has no ongoing link back to the template, so
there's no automatic way to pull in future changes — you set this up
once, yourself. This should rarely matter: contrail-gh's workflow and
README change infrequently, and most contrail _upgrades_ only need you to
merge the Dependabot pull request bumping the pinned version in
`requirements.txt`, not touch anything here.

**One-time setup**, right after creating your repo:

```bash
git remote add template https://github.com/atdr/contrail-gh.git
git fetch template
```

**Call it `template`, not `upstream`.** `gh` picks which repo a command acts on
by remote name, and it ranks exactly three: `upstream`, then `github`, then
`origin`. Give this remote either of the first two and a bare `gh pr create` or
`gh issue create` in your private repo quietly targets this **public** template
instead. Avoid those two names and `origin` wins. `template` also describes the
relationship better: this isn't a fork, and there's nothing upstream of you.

Already added it as `upstream` or `github`? See
[Troubleshooting](#troubleshooting).

**To check for and pull in updates later:**

```bash
git fetch template
git diff template/main -- .github/workflows/ requirements.txt \
  contrail-surface.json .markdownlint-cli2.yaml .mdformat.toml \
  requirements-dev.txt .gitignore
```

The files fall into three groups:

- **Template-owned, pulled by the command below:** everything under `.github/workflows/`,
  `requirements.txt`, `contrail-surface.json`, `.gitignore` and the Markdown config files
  (`.markdownlint-cli2.yaml`, `.mdformat.toml`, `requirements-dev.txt`). `.gitignore` decides
  which of `sync.yml`'s outputs git will see, so it travels with the workflows.
  `contrail-surface.json` is a snapshot of the pinned release's shape, not of your data.
- **Template-owned, pulled by hand:** `README.md`, `AGENTS.md`, `.claude/` and
  `.github/instructions/`. They carry nothing of yours, but you may have edited your README, so they
  are left out of the command. Diff them with
  `git diff template/main -- README.md AGENTS.md .claude/ .github/instructions/` and take what you
  want. `.github/instructions/` briefs Copilot code review on a pin-bump pull request, if you use it.
  Copilot skips `requirements.txt` by default, so the brief applies only once the pull request also
  changes `contrail-surface.json` or `.github/ISSUE_TEMPLATE/bug_report.yml`. The command below
  brings in the first. The second is left out on purpose: the version it quotes is only an example
  in a form, and it is there to attach the brief to bumps in `atdr/contrail-gh`. A bump that leaves
  `contrail-surface.json` unchanged has nothing for the brief to say in your own repo.
- **Yours, never pulled:** `flight_emissions.csv`, `flight_emissions.raw.jsonl`, `passport.html`
  or `passport/`, and any exports in `flighty/` or `openflights/`. The template has a header-only
  CSV and none of the rest.
  `last_checked.txt` is rewritten by the sync about once a month and can be ignored either way.

`flighty/` and `openflights/` are the two directories holding both: each
`README.md` is template-owned, while any CSV beside it is yours. The
template ships no exports, so pulling can't delete one — but if you
resolve conflicts by taking the template wholesale, keep your exports.

Pull just those files rather than merging the whole branch:

```bash
git checkout template/main -- .github/workflows/ requirements.txt \
  contrail-surface.json .markdownlint-cli2.yaml .mdformat.toml \
  requirements-dev.txt .gitignore
# review the diff and re-apply your own version pin (the "contrails==X.Y.Z"
# in requirements.txt) if the template's copy overwrote it — and if you do,
# regenerate contrail-surface.json to match that same pin too (recipe in
# atdr/contrail's docs/contrail-gh.md), or surface-check.yml starts failing
# on every future pull request for a version you're not even running, then:
git add .github/workflows/ requirements.txt \
  contrail-surface.json .markdownlint-cli2.yaml .mdformat.toml \
  requirements-dev.txt .gitignore
git commit -m "Update workflows from contrail-gh"
```

The config files are named alongside the workflows because `markdown.yml` reads
them: pull the workflow without them and the Markdown check runs against
markdownlint's defaults instead of the settings it was written for, or fails
outright with no `requirements-dev.txt` to install mdformat from. They are
listed one by one rather than pulling all of `.github/`, which would restore a
`dependabot.yml` you had deleted.

`requirements-dev.txt` holds the Markdown tooling only, and carries nothing of
yours. Your contrail pin lives in `requirements.txt`, which a Markdown pull
never touches.

`requirements.txt` is the only one carrying anything of yours. `sync.yml`,
`check-instance.yml` and `check-template.yml` all read the pin out of it rather
than repeating it, and `check-template.yml` does nothing outside
`atdr/contrail-gh` — so none of the three needs re-editing after a pull.
`contrail-surface.json` carries nothing of yours either, but it does need to
agree with whatever `requirements.txt` ends up pinning — see the note above if
you re-apply your own pin after a pull.

A pull can also rename a workflow, which changes what the **Actions** tab calls
it. `README.md` isn't in the command above, so yours keeps whatever name it was
written against: if step 3 there sends you to a workflow you can no longer find,
compare it against this repo's copy. The names now match the filenames, so
`sync.yml` is **sync**.

A full `git merge template/main` is possible instead, but needs
`--allow-unrelated-histories` the first time, and will try to merge
`flight_emissions.csv` too — which doesn't make sense, since your copy has
real data and the template's is just a header row. If you go this route,
resolve that file by always keeping your own version
(`git checkout --ours flight_emissions.csv`). Pulling the one file you
actually want is simpler and avoids this entirely.

## Troubleshooting

**`gh` commands here act on `atdr/contrail-gh` instead of my repo.** You named
the template remote `upstream` or `github`, both of which `gh` ranks above
`origin`. Rename it:

```bash
git remote rename upstream template     # or: github template
```

Anything you already created with a bare `gh` command went to that public repo
rather than this one, so it's worth a look before carrying on.

**The first scheduled run failed.** Almost always missing secrets — see step 2. Secrets never
carry over from a template.

**The sync failed saying a source "holds no flights at all".** Your TripIt calendar was read and
lists no flights, and the sync would cancel more than two upcoming ones. Check the feed in TripIt
first: if the flights really were called off, run **sync** from the Actions tab with the **Let an
empty calendar cancel more than two upcoming flights** box ticked, as "Changed and cancelled
flights" describes. If they weren't, leave it unticked. `check-instance.yml` only reports this in
its log and still passes, because a dry run never cancels anything.

**The sync failed with "unrecognized arguments: --force".** The box that lets an empty calendar
cancel more than two flights was ticked, but your own repo's `requirements.txt` pins a contrail
older than 0.10.0, the first release with `--force`. Your flight log was not touched. Raise the pin,
usually by merging the open Dependabot pull request, then run **sync** again with the box ticked.
With the box unticked, `sync.yml` never passes `--force`, so scheduled runs are not affected.

**The commit step failed with a 403.** `permissions: contents: write` is missing from the
`commit` job in `sync.yml`. `GITHUB_TOKEN` has been read-only by default since February 2023.

**Rows say `unparsed`.** contrail found something that looked like a flight but couldn't
confidently read the carrier, flight number, or airports from it. Check the `raw_summary` column
and fill the emissions in by hand if you want them counted — the figure counts from the next run
onwards. If you see a pattern of these, it's worth
[opening an issue](https://github.com/atdr/contrail/issues) on contrail.

**A pull request fails on "must not delete flight data".** It removes a row, the raw log,
or an export in `flighty/` or `openflights/`. Usually that's a merge or a rebase gone sideways
rather than an intention, so check the diff first. If you did mean it — replacing a superseded export,
say — add the label `allow-data-loss` to the pull request and re-run the check.

**`passport.html` didn't change after a sync.** That's expected. A sync rebuilds it but only
commits the new copy when something on it changed: a flight added or corrected, a flight departing,
a contrail upgrade. Otherwise only the build timestamp would differ, so the file is left alone.

**The sync failed on the Passport.** The sync's own data was still committed: the Passport is built
before the commit but can't block it, and the run is marked failed afterwards so you notice. Read
the Sync step's log. A contrail upgrade that broke it would usually have failed `check-instance.yml`
on its pull request first.

**The workflow stopped running.** GitHub documents that it disables a public repository's scheduled
workflows after 60 days of no repository activity, and does not say whether private ones are
treated the same. `last_checked.txt` is committed at least once a month, even by a failing sync, to
prevent this, but if it happens, re-enable the workflow from the Actions tab.

## License

MIT — see [LICENSE](LICENSE).

<!-- This file is wrapped at 100, not the 80 the rest of the repo uses. -->

<!-- markdownlint-configure-file {
  "MD013": { "line_length": 100, "tables": false, "code_blocks": false }
} -->
