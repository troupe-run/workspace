# troupe workspace

The folder the troupe-run orchestrator session starts in. This repository tracks only the files that set the
workspace up; the repository clones and everything else here are ignored (see `.gitignore`).

## What's tracked

- `.claude/settings.json`: the plugins this session loads, including troupe-run's `troupe-coordination`,
  `troupe-decisions` and `troupe-rules`.
- `orchestra.json`: the team's setup (org, repositories, board, load limits, stray-process patterns). Its
  `github.repos` is the list the setup script clones, each into a folder of its own name unless `github.folders` gives
  it another.
- `.envrc`: environment for local checks.
- `scripts/`: setup and helpers.

## Setting up a machine

```sh
git clone <this repository> ~/Projects/troupe
cd ~/Projects/troupe
scripts/setup.sh          # clone what's missing, make the plugins available
scripts/setup.sh --check  # report what's missing, change nothing
```

`troupe-run/.github` is cloned into `dot-github/`. In a folder named `.github/` it would share a path with this
repository's own `.github/`, and a `git pull` here could write files into that clone without a warning. So the script
refuses a clone folder that starts with a dot, or one this repository could track. If a clone is still in a folder
named after its repository when `github.folders` gives another, the script stops and prints the `mv` command.

The script never changes an existing clone. It installs the troupe-run plugins at user scope and then disables them
there, so they load only where a folder's own `.claude/settings.json` turns them on: this workspace, each troupe-run
repository and those repositories' worktrees. They stay off in unrelated projects.

Registering the repositories with Orca isn't part of the script yet.

## Licence

Apache-2.0; see `LICENSE`.
