# Repository Guidelines

## Project Structure & Module Organization
The automation code lives under `ProjectSentinel/`, with executable Bash scripts in `ProjectSentinel/scripts/`, configuration assets in `ProjectSentinel/configs/`, reference docs in `ProjectSentinel/docs/`, and runtime output in `ProjectSentinel/logs/`. Numbered `specs/###-*` folders hold the authoritative specs; update the matching docs before touching implementation. Agent utilities that scaffold plans and tasks are in `.specify/`; run these helpers instead of manually recreating templates.

## Build, Test, and Development Commands
From the repository root, use `bash .specify/scripts/bash/check-prerequisites.sh --json` to confirm the current branch maps to a prepared spec directory before starting work. Running `bash ProjectSentinel/scripts/ci_check.sh` should become the one-stop quality gate (wire in shellcheck, bats, and dry-run hooks there as scripts land). For ad-hoc checks, run `bash ProjectSentinel/scripts/<name>.sh --dry-run` so you honor the idempotent contract and leave traces under `ProjectSentinel/logs/`.

## Coding Style & Naming Conventions
Target Bash 5.0+ with POSIX-compatible constructs; prefer `set -euo pipefail`, lowercase `snake_case` function names, and 4-space indentation for blocks and heredocs. Keep scripts executable (`chmod +x`) and place shared helpers in `ProjectSentinel/scripts/lib/` once the library takes shape. File names should describe their role (`setup_conda.sh`, `switch_mirrors.sh`); add `.example` companions only when secrets or host-specific values are unavoidable.

## Testing Guidelines
Lint every script with `shellcheck` and document suppressions inline when unavoidable. Write bats-core tests under `ProjectSentinel/tests/` using the `<script>_spec.bats` pattern and keep them idempotent. When adding new CLI flags, pair them with a bats case and note the expected log entry in `docs/ops-cookbook.md`. Aim for coverage of every exit path that touches package managers or filesystem mutations.

## Commit & Pull Request Guidelines
Follow the existing history: concise subject lines that capture the user-facing change (Chinese or English is acceptable), with additional detail in the body if context is complex. Reference the spec ID (e.g., `001-dev-env-setup`) in either the subject or first paragraph so reviewers can trace requirements. Pull requests should link the relevant spec documents, list test commands run, and include before/after notes for any configuration defaults. Attach log excerpts or screenshots only when they clarify behavioural changes.

## Security & Configuration Notes
Back up active system files to `ProjectSentinel/configs/backup/<timestamp>` before editing; scripts that alter package sources must restore the original on failure. Store downloaded installers outside version control and verify signatures with `gpg --verify` before executing. Keep security-sensitive defaults (such as mirror URLs) in data files under `ProjectSentinel/configs/` so they can be audited and swapped without touching executable code.
