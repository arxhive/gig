# gig - fuzzy git helpers: worktrees, branches, tags, browse
# https://github.com/arxhive/gig
#
# Commands:
#   gig            fzf-pick a git worktree across your source roots; ENTER to cd,
#                  CTRL-X to remove it
#   git-br         fzf-pick a branch (local or remote), print its name
#   git-check      fzf-pick a branch and check it out (tracks remotes)
#   git-tags       fzf-pick a tag and check out its commit
#   gbrowse [path] open the repo (optionally a path) in your browser
#   gbrowsecopy [path]  copy that URL to the clipboard instead
#
# Deps: git, fzf
#
# Config:
#   GIG_ROOTS    space-separated "path:max-depth" specs that `gig` scans for
#                worktrees. Default: "$HOME/src:2 $HOME/gig:1"
#   GIG_BROWSER  browser command for gbrowse (default: OS opener)

# Portable "open a URL" and "copy to clipboard" helpers.
_gig_open() {
  if [ -n "${GIG_BROWSER:-}" ]; then
    "$GIG_BROWSER" "$@"
  elif command -v open >/dev/null 2>&1; then
    open "$@"
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$@"
  else
    echo "gig: no opener found; url: $*" >&2
    return 1
  fi
}

_gig_copy() {
  if command -v pbcopy >/dev/null 2>&1; then
    pbcopy
  elif command -v wl-copy >/dev/null 2>&1; then
    wl-copy
  elif command -v xclip >/dev/null 2>&1; then
    xclip -selection clipboard
  else
    echo "gig: no clipboard tool (pbcopy/wl-copy/xclip)" >&2
    cat >/dev/null
    return 1
  fi
}

# Build a browser URL for the current repo (+ optional path) from its origin.
# Supports GitHub, Azure DevOps, and ssh-style remotes.
_gig_url() {
  local path_arg="${1:-}" fetch_url url_portion
  fetch_url=$(git config --get remote.origin.url)

  if [[ $fetch_url == *"https"* ]]; then
    # https://github.com/owner/repo.git -> strip .git and any user@ portion
    url_portion="${fetch_url%.git}"
    url_portion=$(echo "$url_portion" | sed 's#://[^@]*@#://#')
  elif [[ "$fetch_url" == *"ssh://"* ]]; then
    local url_without_prefix="${fetch_url#ssh://}"
    local extracted_part="${url_without_prefix#*/}"
    url_portion="${extracted_part%.git}"
  else
    # git@github.com:owner/repo.git -> take the part after ':'
    url_portion="$(echo "$fetch_url" | awk -F':' '{print $2}')"
    url_portion="${url_portion%.git}"
  fi

  if [[ "$url_portion" == *"azure.com"* ]]; then
    echo "$url_portion?path=$path_arg"
  elif [[ "$url_portion" == *"github.com"* ]]; then
    echo "$url_portion/blob/main$path_arg"
  else
    echo "https://github.com/$url_portion/blob/main$path_arg"
  fi
}

# Open the repo (optionally a path within it) in the browser.
gbrowse() {
  _gig_open "$(_gig_url "${1:-}")"
}

# Print and copy the repo URL to the clipboard.
gbrowsecopy() {
  local url
  url="$(_gig_url "${1:-}")"
  echo "$url"
  printf '%s' "$url" | _gig_copy
}

# fzf-pick a branch (local or remote), print its bare name.
git-br() {
  git rev-parse HEAD >/dev/null 2>&1 || return

  git branch --color=always --all --sort=-committerdate |
    grep -v HEAD |
    fzf --height 50% --ansi --no-multi --preview-window right:65% |
    sed "s/.* //"
}

# fzf-pick a branch and check it out. Remote branches are checked out with --track.
git-check() {
  git rev-parse HEAD >/dev/null 2>&1 || return

  local branch
  branch=$(git-br)
  if [[ "$branch" = "" ]]; then
    echo "No branch selected."
    return
  fi

  if [[ "$branch" = 'remotes/'* ]]; then
    git checkout --track "$branch"
  else
    git checkout "$branch"
  fi
}

# fzf-pick a tag and check out the commit it points at.
git-tags() {
  local tag sha
  tag=$(git show-ref --tags | fzf --header TAGS)
  if [ -n "$tag" ]; then
    sha=$(echo "$tag" | awk '{print $1}')
    git checkout "$sha"
  fi
}

# Git Worktree Picker - navigate and manage git worktrees across your source
# roots with fzf. ENTER cds into a worktree; CTRL-X removes one.
gig() {
    # typeset_silent: suppress zsh's auto-print when re-declaring an
    # already-set local on subsequent loop iterations.
    emulate -L zsh
    setopt typeset_silent

    # "<path>:<max-glob-depth>" - depth tuned per root to avoid descending
    # into large irrelevant trees. Override via $GIG_ROOTS.
    local -a search_specs
    if [[ -n "${GIG_ROOTS:-}" ]]; then
        search_specs=( ${(s: :)GIG_ROOTS} )
    else
        search_specs=(
            "$HOME/src:2"
            "$HOME/gig:1"
        )
    fi

    local -a worktrees paths
    local last_msg=""
    local column_header
    column_header=$(printf '%-35s        %-45s                    %s' "REPO" "BRANCH" "PATH")
    local base_header="ENTER: cd to worktree | CTRL-X: remove worktree | ESC: cancel"

    while true; do
        worktrees=()
        paths=()

        {
            local spec base_dir max_depth
            local -a git_dirs
            for spec in "${search_specs[@]}"; do
                base_dir="${spec%:*}"
                max_depth="${spec##*:}"
                [[ -d "$base_dir" ]] || continue

                git_dirs=()
                case $max_depth in
                    1) git_dirs=( "$base_dir"/*/.git(N/) ) ;;
                    2) git_dirs=( "$base_dir"/*/.git(N/) "$base_dir"/*/*/.git(N/) ) ;;
                    3) git_dirs=( "$base_dir"/*/.git(N/) "$base_dir"/*/*/.git(N/) "$base_dir"/*/*/*/.git(N/) ) ;;
                esac

                for git_dir in "${git_dirs[@]}"; do
                    local repo_root="${git_dir:h}"

                    local wt_output wt_lines
                    wt_output=$(command git -C "$repo_root" worktree list 2>/dev/null)
                    wt_lines=("${(@f)wt_output}")

                    [[ ${#wt_lines[@]} -lt 2 ]] && continue

                    local repo_name="${repo_root:t}"
                    for line in "${wt_lines[@]}"; do
                        [[ -z "$line" ]] && continue

                        local wt_path="${line%% *}"
                        local branch=""
                        if [[ "$line" == *"["*"]"* ]]; then
                            branch="${line##*\[}"
                            branch="${branch%%\]*}"
                        else
                            branch="(detached)"
                        fi

                        worktrees+=("${(r:35:: :)repo_name}        ${(r:45:: :)branch}                    $wt_path")
                        paths+=("$wt_path")
                    done
                done
            done
        } &>/dev/null

        if [[ ${#worktrees[@]} -eq 0 ]]; then
            [[ -n "$last_msg" ]] && print "$last_msg"
            print "No git worktrees found in ${search_specs[*]%:*}"
            return 0
        fi

        local header="$base_header"
        [[ -n "$last_msg" ]] && header="$last_msg"$'\n'"$base_header"

        local result
        result=$(printf '%s\n' "${worktrees[@]}" | command fzf \
            --header="$header"$'\n'"$column_header" \
            --header-lines=0 \
            --ansi \
            --reverse \
            --expect=ctrl-x \
            --preview="command git -C {3} log --oneline -10 2>/dev/null || echo 'No commits'" \
            --preview-window=down:10)

        [[ -z "$result" ]] && return 0

        local -a result_lines
        result_lines=("${(@f)result}")
        local key="${result_lines[1]}"
        local selection="${result_lines[2]}"

        # NOTE: do not name this `path` - zsh ties `path` to `$PATH`, which
        # would clobber command lookup for git below.
        local selected_path=""
        local i
        for i in {1..${#worktrees[@]}}; do
            if [[ "${worktrees[$i]}" == "$selection" ]]; then
                selected_path="${paths[$i]}"
                break
            fi
        done

        if [[ -z "$selected_path" ]]; then
            last_msg="ERROR: could not match selection"
            continue
        fi

        case "$key" in
            ctrl-x)
                local main_repo
                main_repo=$(command git -C "$selected_path" rev-parse --git-common-dir 2>/dev/null)
                main_repo="${main_repo:h}"

                if [[ ! -d "$main_repo" ]]; then
                    last_msg="ERROR: main repo not found for $selected_path"
                    continue
                fi

                local rm_err rm_rc
                rm_err=$(command git -C "$main_repo" worktree remove "$selected_path" --force 2>&1)
                rm_rc=$?
                if (( rm_rc == 0 )); then
                    last_msg="Removed: $selected_path"
                else
                    last_msg="ERROR removing $selected_path: ${rm_err##*$'\n'}"
                fi
                ;;
            *)
                if [[ -d "$selected_path" ]]; then
                    cd "$selected_path" || return 1
                    print "Changed to: $selected_path"
                    return 0
                else
                    print "Directory not found: $selected_path"
                    return 1
                fi
                ;;
        esac
    done
}
