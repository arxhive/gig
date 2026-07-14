# gig

> Fuzzy git helpers: worktrees, branches, tags, and browse.

`gig` is a handful of [fzf](https://github.com/junegunn/fzf)-powered git commands. Its headline act is a **worktree picker** that scans your source roots, lists every worktree across every repo, and lets you jump into one (or remove it) in two keystrokes. It also fuzzy-picks branches and tags, and opens the current repo in your browser.

## Demo

```
$ gig
ENTER: cd to worktree | CTRL-X: remove worktree | ESC: cancel
REPO                    BRANCH               PATH
> stow                  main                 ~/src/stow
  api                   feat/checkout        ~/gig/api-feat-checkout
  api                   main                 ~/src/api
└─ git log --oneline -10 preview ─────────────────────────────┘
```

## Install

```sh
git clone https://github.com/arxhive/gig.git ~/src/gig
~/src/gig/install.sh
source ~/.zshrc
```

The installer appends a single `source` line to `~/.zshrc` that points at the cloned `gig.zsh`, so `git pull` keeps you up to date. To uninstall, delete the `# >>> gig >>>` block from `~/.zshrc`.

> `gig` uses **zsh** (the worktree picker relies on zsh globbing). The branch, tag, and browse commands are portable, but the suite is distributed as a zsh file.

## Dependencies

| Tool | Purpose | Install |
|------|---------|---------|
| [git](https://git-scm.com/) | everything | preinstalled / `brew install git` |
| [fzf](https://github.com/junegunn/fzf) | fuzzy picker | `brew install fzf` |

Clipboard for `gbrowsecopy` uses `pbcopy` (macOS), or `wl-copy` / `xclip` (Linux).

## Commands

| Command | What it does |
|---------|--------------|
| `gig` | fzf-pick a git **worktree** across your source roots. `ENTER` cds into it, `CTRL-X` removes it (with a `git log` preview). |
| `git-br` | fzf-pick a branch (local or remote) and print its bare name. Handy in scripts/pipes. |
| `git-check` | fzf-pick a branch and check it out. Remote branches are checked out with `--track`. |
| `git-tags` | fzf-pick a tag and check out the commit it points at. |
| `gbrowse [path]` | Open the repo (optionally a file path) in the browser. Understands GitHub, Azure DevOps, and ssh-style remotes. |
| `gbrowsecopy [path]` | Same URL, copied to the clipboard instead of opened. |

## Usage examples

Hop between worktrees:

```sh
gig
```

Check out a branch without typing its name:

```sh
git-check
```

Open the current file's repo page, or a specific path, in the browser:

```sh
gbrowse
gbrowse /src/api/handler.go
```

Use `git-br` in a pipe (e.g. diff against a chosen branch):

```sh
git diff "$(git-br)"
```

## Configuration

| Variable | Default | Meaning |
|----------|---------|---------|
| `GIG_ROOTS` | `$HOME/src:2 $HOME/gig:1` | Space-separated `path:max-depth` specs that `gig` scans for worktrees. Depth bounds how far below each root it globs for repos. |
| `GIG_BROWSER` | (unset) | Browser command for `gbrowse`; falls back to the OS default opener. |

Example - scan extra roots:

```sh
export GIG_ROOTS="$HOME/src:2 $HOME/gig:1 $HOME/work:1"
```

## License

MIT - see [LICENSE](LICENSE).
