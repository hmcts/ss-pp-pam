# Contributing

See `AGENTS.md` for the working rules and `docs/standards.md` for coding standards.

## Branches

- `feature/<short-description>` – solution changes
- `sync/dev-export-<yyyy-mm-dd>` – export from Dev, nothing else
- `chore/<short-description>` – scripts, docs, tooling

## Workflow

1. Branch from `main`.
2. Make changes in Dev, then export with `scripts/export-solution.ps1`.
3. Commit the export on its own, separate from any script or documentation changes.
4. Open a PR using the template and complete the checklist.
5. Merge after review. Don't push to `main`.
6. Delete the branch, both remote and local, and pull `main` (see "Branch cleanup" in `AGENTS.md`).
