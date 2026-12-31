# devvm

One Lima VM (Ubuntu 24.04, arm64) for every project, driven over SSH from the Mac. `README.md` explains each part and why it is so; read the section you are changing.

## Commands

- `./run verify`: the done-check, `shellcheck` on every shell script. The pre-push hook runs it; `./run test` is the same.
- `./run setup`: register the git hooks. On the Mac it also creates the VM.
- `./run update`: on the Mac only. Pulls this repo, then applies it to the VM with a restart, which ends every session in the VM.

`dev` and `build` do nothing here.

## Layout

- `dev.yaml`: the machine, the version pins (`param:`), the probes, and the provision steps in the order they run.
- `provision/<name>.sh`: one script per step. `files/`: what the steps write into the VM.
- With `README.md`, these are the whole environment. Never fix the VM by hand (`sudo apt install`): add it here, or the next rebuild loses it.

## Conventions

- Provision scripts run on every boot, so they skip work already done.
- A best-effort step warns with a line starting `! ` and does not fail the boot.
- Provision scripts see `param:` values as `$PARAM_<Key>`, never `env:` values.
- A new pin in `param:` needs a `# renovate:` comment on the line directly above it, or Renovate skips it silently.
- When you drop a workaround, leave a `GONE:` note where it was.
- Know where a script runs: `bootstrap.sh`, `update-vm.sh` and `make-bookmarks.sh` on the Mac; `clone-all.sh`, `update-rules.sh`, `migrate-repo.sh`, `setup-github.sh` and `free-space.sh` in the VM.

## Project standards

Change a rule in `prule/engineering-rules`, never in `files/projects-CLAUDE.md`, which holds only what the rules leave out. Then keep these in step: the table under "Project standards" in `README.md`, `files/skills/apply-project-standards/SKILL.md` and `files/bin/standards-check`, and run `./update-rules.sh` in the VM to pull the change into every repo that vendors `docs/rules/`.

`files/CLAUDE.md` and `files/projects-CLAUDE.md` are not instructions for this repo. They become `~/.claude/CLAUDE.md` and `~/projects/CLAUDE.md` in the VM. Edit them here, never the copies.

## Never edit

- `worktrees.tsv` and `not-in-git.txt`: `make-manifest.sh` writes them. It also writes `repos.tsv`, where a path may be changed by hand.
