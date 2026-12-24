---
name: new-repo-from-template
description: Start a new cobolverse repository from cob_template - rename, replace the Luhn sample with the real project, keep the checks, register the repo. Use when creating a new repo from this template.
---
<!-- Generated from .agents/skills/new-repo-from-template/SKILL.md by tools/sync_agents.py. Edit the source, then run make sync-agents. -->

# New repository from this template

## Purpose

A new repository that starts with every check working, and no sample left.

## Procedure

1. Create it from the template (GitHub: "Use this template", or
   `gh repo create cobolverse/<name> --template cobolverse/cob_template --public`).
2. In the new repo, run `scripts/init-project.sh <name> "<one-line summary>"`.
   It renames the project in `project.yaml`, README, CODEOWNERS and the
   devcontainer, and resets `CHANGELOG.md`.
3. Replace the sample, keeping the shape: your copybooks in `src/copy/`,
   subprograms in `src/lib/`, programs in `src/app/`; update
   `architecture.components`, `interfaces` and `entry_points` in
   `project.yaml`, the `Makefile` build rule, and `quality.mutation.targets`.
4. Write a spec per interface in `specs/implemented/` (or `proposed/`), and
   delete the Luhn specs, tests, evals and `tests/mutation/equivalent.txt`
   entries.
5. Replace the evals in `evals/tasks/` with ones about your code
   (`docs/AGENT-EVALS.md`); keep at least one per category.
6. `make validate`, `FULL=1 make validate`, then apply the ruleset:
   `scripts/apply-ruleset.sh cobolverse/<name>`.
7. Add the repository to the cobolverse project and to Awesome-COBOL
   (`data/resources.json`), and to the cobolverse.github.io catalog.

## Output

A first PR in the new repo with a green CI, and the ruleset applied.

## Restrictions

Keep `STANDARD.md`'s required files and checks (`make check-standard`). A
language other than COBOL replaces `tools/cobol_*` with that language's
formatter and linter behind the same make targets.
