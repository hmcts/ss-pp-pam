# Power Platform solution repo template

Template for repos holding an exported and unpacked Power Platform solution.

> **Created a repo from this template?** Replace this heading and paragraph with the repo's name, what the solution and app do, who owns it and how to raise issues (see "Process" in `docs/standards.md`). Then fill in your environment's details in Setup and delete the parts that only apply to the template: Setup step 1, the `gh repo create --template` tip, "Adding to an existing repo" and this note.

## Prerequisites

The script checks for these and fails if they're missing; it doesn't install anything.

- **Power Platform CLI (`pac`)** on PATH. Install with `dotnet tool install --global Microsoft.PowerApps.CLI.Tool` or the VS Code Power Platform Tools extension. Check with `pac help`.
- **Git** on PATH.
- **Windows PowerShell 5.1 or PowerShell 7.**
- **Access to the Dev environment**, with permission to export the solution. The script signs in via a `pac` auth profile, which opens a browser the first time.
- If scripts are blocked by policy, run with `powershell -ExecutionPolicy Bypass -File`.
- **Optional:** Python 3, for the FormXml extraction tools used by the `document-solution` skill. Not used by the script.
- **Optional:** GitHub CLI (`gh`), for creating repos from this template (`gh repo create <name> --template hmcts/ss-pp-solution-template`) and opening PRs from the command line. Not used by the script.

## Setup

1. Create a repo from this template.
2. Edit `solution.config.json`:
   - `environment.url` and `environment.profileName` – the Dev environment (shared by every solution listed). Name the profile after the environment, e.g. `HMCTS-SmallSystems-DEV`.
   - `solutions` – one `{ "name", "appShortName" }` entry per solution in that environment.
3. Sign in to the environment once in a normal terminal. Either `pac auth create --name <profileName> --environment <url>`, or name an existing profile: `pac auth name --index N --name <profileName>`. The script reuses a profile matched by name or URL, and only creates one if none exists (this can hang with no prompt when run non-interactively).
4. Run the export (use `powershell -ExecutionPolicy Bypass -File` if scripts are blocked). Add `-Solution <name>` to export just one:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\export-solution.ps1
```

The script makes the selected profile your active pac profile. Canvas app folders keep the app's schema prefix (e.g. `ddat_`).

5. Review `git status` and commit.
6. Update this README for the new repo (see the note at the top).

## Adding to an existing repo

Do this on a branch, e.g. `chore/adopt-solution-template`.

1. Copy in `scripts/`, `solution.config.json`, `.template-sync.json` and `.github/skills/`. Merge `.gitignore`, `.gitattributes`, `AGENTS.md` and the README sections by hand; don't overwrite existing files.
2. Edit `solution.config.json` with the Dev URL, profile name and solutions.
3. Fit the layout:
   - Existing unpacked source, legacy export scripts or `app-source/` folders are often stale or incomplete. Prefer re-exporting with the script, then delete the old layout and legacy scripts.
   - Only zips? Run the script to unpack, then delete the zips.
   - Existing solution documentation? Move it to `solutions/<SolutionName>/docs` (see the `document-solution` skill), with workshop notes and requirement lists in its `_inputs/`. Fold any repo-specific agent instructions into `AGENTS.md` or a skill.
   - No README yet? Write one with the repo's name, purpose, owner and how to raise issues, and keep the template's Setup section.
4. Commit the scaffolding and layout move.
5. Run the script and commit the re-export separately. The first export may show churn from tooling version or format differences.
6. Open a PR with both commits.

## Keeping up to date with the template

Repos made from this template don't receive its later changes automatically. The `sync-from-template` skill (`.github/skills/sync-from-template/SKILL.md`) brings them in:

- Agents check for template updates at the start of every session (see "Before starting work" in `AGENTS.md`) and offer to sync.
- To sync by hand, ask Copilot to "sync from template". It updates the shared files (`AGENTS.md`, `docs/standards.md`, `scripts/` and so on) on a branch, suggests README changes, and opens a PR.
- `.template-sync.json` records the template commit last synced. List any shared files the repo deliberately keeps different in `localFiles`.
- Change shared files in the template, not in the repos made from it.

## Standards and guidelines

- `AGENTS.md` – rules for humans and AI agents
- `docs/standards.md` – HMCTS LCPT Power Platform coding standards
- `CONTRIBUTING.md` and `.github/pull_request_template.md` – workflow and PR checklist
- `docs/testing/` – manual test write-ups and results (see `docs/testing/README.md`)
- `.github/skills/document-solution/` – how solution documentation is written; ask Copilot to "document the solution"

## Layout

- `solutions/<SolutionName>/src` – unpacked solution source (committed, includes canvas app `.msapp` files)
- `solutions/<SolutionName>/canvas-apps/<app>` – unpacked canvas app source for review and diffs
- `solutions/<SolutionName>/deployment-settings` – per-environment settings (no secrets)
- `solutions/<SolutionName>/docs` – business and technical documentation (not touched by the script)
- `out/` – export output (ignored)

## What the script does

1. Selects the `pac` auth profile, creating it if missing.
2. Exports the unmanaged solution from Dev.
3. Unpacks it to `src`.
4. Recreates `canvas-apps` by running `pac canvas unpack` on every `.msapp`.

The `.msapp` files under `src/CanvasApps` are the deployable artifacts and must be kept for `pac solution pack`.
To rebuild one from source: `pac canvas pack --sources canvas-apps\<app> --msapp <file>.msapp`.

## Known export churn

Canvas app `*.meta.xml` files that call a flow contain a `workflowName` GUID (in `parameterHints` / `parameterHintsV2`) that changes on every export. Don't commit a diff that only changes these values. Revert them with `git checkout -- <file>`. They are not stripped by the script because the app may need them when packed.
