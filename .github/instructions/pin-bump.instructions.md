---
applyTo: "requirements.txt"
---

# Reviewing a contrails pin bump

Apply this only to a pull request that changes the `contrails==X.Y.Z` pin in
`requirements.txt`, usually Dependabot's. Ignore it for any other change to the
file. This brief is a review aid: it comments, it never replaces the person who
decides what the template owes.

This file ships in every repo created from `atdr/contrail-gh`, so first work out
which repo the pull request is in. Judge by the repository's owner and name, not
by the wording of anything in it. Only `atdr/contrail-gh` is the template.

## In `atdr/contrail-gh`

1. Read the `surface` check result and the comment `pin-bump.yml` posted on the
   pull request. The comment holds the surface diff and the regenerated
   `contrail-surface.json`. If there is no such comment and `surface` is green,
   the bump needs only the mechanical reactions: say so and stop.
2. For each key in the diff, find its row in the table in
   [atdr/contrail's docs/contrail-gh.md](https://github.com/atdr/contrail/blob/main/docs/contrail-gh.md)
   and name the reaction the template owes:
   - `csv_fields`: the header of `flight_emissions.csv`, and the README if users
     should know about the new column.
   - `importers`: an environment variable in both `sync.yml` and
     `check-instance.yml`; for an importer that reads a file, also a directory,
     a `.gitignore` entry and a guard in `check-template.yml` that
     `atdr/contrail-gh` never holds one.
   - `providers`: an environment variable, so it can be selected.
   - `storages` and `raw_logs`: an environment variable if contrail exposes a
     way to select it. A raw log that writes a file in the repo also goes into
     `file_pattern` in `sync.yml` and gets a `check-template.yml` guard.
   - `subcommands`: no default. Ask whether instance owners should be shown how
     to use it (Passport is the worked example) or whether it is internal. Say
     which you think and why, and leave the decision to the reviewer.
   - A new durable output file: `file_pattern` in `sync.yml`.
3. Say which of those reactions are already in the diff and which are missing.
   Do not count `pin-bump.yml`'s own commits (the quoted pins and the CSV
   header) as the reaction to a surface change.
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
2. If neither exists yet, say the template has not reacted to this release, and
   advise waiting for it. The template holds a new release for three days, so
   an instance's bump can arrive first.
3. Once it exists, point the author at "Staying up to date" in the README: pull
   the template's workflows, `contrail-surface.json` and the other
   template-owned files, then re-apply the repo's own pin if the copy overwrote
   it. `README.md`, `AGENTS.md` and `.claude/` are taken by hand.
4. Never suggest deleting or editing `flight_emissions.csv`, the raw log or
   anything in `flighty/` or `openflights/` to make a check pass.
5. The same rules apply as above: squash merge, and no `@dependabot rebase` or
   `@dependabot recreate` once anything is pushed to the branch.
