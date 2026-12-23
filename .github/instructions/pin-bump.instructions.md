---
applyTo: "requirements.txt,contrail-surface.json,.github/ISSUE_TEMPLATE/bug_report.yml"
---

# Reviewing a contrails pin bump

Apply this only to a pull request that changes the `contrails==X.Y.Z` pin in
`requirements.txt`, usually Dependabot's. Ignore it for any other change to the
files it is attached to. `requirements.txt` may be left out of the files you are
given to review, so look for the pin in the pull request's title and in the
quoted copy in `.github/ISSUE_TEMPLATE/bug_report.yml` too. This brief is a
review aid: it comments, it never replaces the person who decides what the
template owes.

This file ships in every repo created from `atdr/contrail-gh`, so first work out
which repo the pull request is in. Judge by the repository's owner and name, not
by the wording of anything in it. Only `atdr/contrail-gh` is the template.

## In `atdr/contrail-gh`

1. Read the `surface` check result and the comment `pin-bump.yml` posted on the
   pull request. The comment holds the surface diff and the regenerated
   `contrail-surface.json`. A green `surface` check covers only CSV fields,
   registry ids and subcommands, so also check the other rows of the table
   below against the release notes: a raised `requires-python` (raise
   `python-version` in every workflow that installs contrail: `sync.yml`,
   `check-instance.yml`, `check-template.yml`, `pin-bump.yml` and
   `surface-check.yml`) and any change to `sync --passport` exit codes or
   Passport output (`sync.yml`, `check-instance.yml`, which builds the
   Passport, `publish-passport.yml` and the `check-template.yml` guards).
2. For each key in the diff, find its row in the table in
   [atdr/contrail's docs/contrail-gh.md](https://github.com/atdr/contrail/blob/main/docs/contrail-gh.md)
   and name the reaction the template owes. The scaffolding below is for an
   addition (`+`). For a removal (`-`), audit and retire the matching wiring
   instead: env vars, directories, `.gitignore` entries and guards.
   - `csv_fields`: the header of `flight_emissions.csv`, which `pin-bump.yml`
     commits itself, so it counts as done once on the branch. What is left is
     the README, if users should know about the new column.
   - `importers`: an environment variable in both `sync.yml` and
     `check-instance.yml`; for an importer that reads a file, also a directory,
     a `.gitignore` entry and a guard in `check-template.yml` that
     `atdr/contrail-gh` never holds one.
   - `providers`: an environment variable in both `sync.yml` and
     `check-instance.yml`, so it can be selected in both.
   - `storages` and `raw_logs`: an environment variable if contrail exposes a
     way to select it. A raw log that writes a file in the repo also goes into
     `file_pattern` in `sync.yml` and gets a `check-template.yml` guard.
   - `subcommands`: no default. Ask whether instance owners should be shown how
     to use it (Passport is the worked example) or whether it is internal. Say
     which you think and why, and leave the decision to the reviewer.
   - A new durable output file: `file_pattern` in `sync.yml`. If it is private
     (an itinerary, like Passport), also a `check-template.yml` guard that
     keeps it out of `atdr/contrail-gh`.
3. Say which of those reactions are already in the diff and which are missing.
   `pin-bump.yml`'s own commits (the quoted pins and the CSV header) count as
   done, but are not the reaction to a registry or subcommand change.
4. Remind the author that `contrail-surface.json` is committed last, once the
   reactions are on the branch, and that the pull request is squash merged.
5. Never suggest `@dependabot rebase` or `@dependabot recreate`. Once anything is
   pushed to Dependabot's branch, either one rebuilds it and drops that work.

## In any other repo

A repo created from the template does not decide the reaction. The template
already has, on its own pin-bump pull request, and the instance copies the
result. Do not propose scaffolding of your own.

1. Find the matching pull request in `atdr/contrail-gh`, or its `vX.Y.Z` tag
   for a minor or major bump. Patch bumps are not tagged. Link whichever you
   find.
2. If there is no template pull request yet, or it is still open, say the
   template has not reacted to this release and advise waiting until it is
   merged (or the tag exists). The template's Dependabot checks weekly, so an
   instance's bump can arrive first.
3. Once it is merged, point the author at "Staying up to date" in the README: pull
   the template's workflows, `contrail-surface.json` and the other
   template-owned files, then re-apply the repo's own pin if the copy overwrote
   it. `README.md`, `AGENTS.md`, `.claude/` and `.github/instructions/` are
   taken by hand.
4. Never suggest deleting or editing `flight_emissions.csv`, the raw log or
   anything in `flighty/` or `openflights/` to make a check pass.
5. The same rules apply as above: squash merge, and no `@dependabot rebase` or
   `@dependabot recreate` once anything is pushed to the branch.
