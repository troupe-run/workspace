# The troupe workspace

This folder is where the troupe-run orchestrator runs (the `troupe-coordination` plugin's `orchestrator` skill). It's
a repository, troupe-run/workspace, that tracks only the files that set the workspace up; the clones and everything
else here are ignored (`.gitignore`). `README.md` says how to set up a machine.

## Where things are

- **Plan file:** `NEXT.md`. It's local and untracked, never committed here.
- **Workspace config:** `orchestra.json`: the org, the repositories and the folder each is cloned into
  (`github.repos`, `github.folders`), the board, the load limit and the stray-process patterns.
- **Clones:** one folder per repository in `orchestra.json`, beside this file. troupe-run/.github is in `dot-github/`.
- **Worktrees:** `~/orca/workspaces/<repo>/<worktree name>`, one per change. Never switch the clones here off their
  default branch for a change.
- **Resume folder:** `resume/` in this folder (untracked). Resume notes go there before a planned restart.
- **The board:** troupe-run's project 1, "troupe roadmap".

## Limits

- **Load:** don't add a worker, or start a full check, while the machine's 1-minute load is over 40
  (`orchestra.json`'s `machine.load.limit`).
- **Stray processes:** after a merge, check for leaked test processes with `pgrep -fl '<pattern>'` for each pattern in
  `orchestra.json`'s `machine.strays`. Read the list: a pattern can also match a session whose prompt quotes it.

## Changing this repository

`main` is protected: a pull request from a branch in its own worktree, signed off with `git commit -s`, merged by
rebase through the merge queue. DCO is the one required check; there's no OpenSpec change and no Claude review here.
The owner queues each pull request.
