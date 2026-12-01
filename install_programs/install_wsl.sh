#!/usr/bin/env bash
# S6C WSL terminal setup: one entry point for a fresh WSL distro and updates.
#
#   bash <(wget -qO- https://raw.githubusercontent.com/cschambers2101/stow/main/install_programs/install_wsl.sh)
#   bash ~/.dotfiles/install_programs/install_wsl.sh
#
# Installs only the terminal/CLI tools and dotfiles relevant to a WSL session,
# omitting Dank/Dux Material Shell, window managers, GUI apps and hardware setup.
#
# Usage: install_wsl.sh [--strict] [--no-pull] [--help]
#
# Phase A below is deliberately standalone -- no lib/common.sh -- because it has
# to run before the repo exists. It ends by re-execing the repo's own copy, so
# Phase B always runs the newest code.

set -u

REPO_HTTPS="${S6C_REPO_HTTPS:-https://github.com/cschambers2101/stow.git}"
REPO_SSH="${S6C_REPO_SSH:-git@github.com:cschambers2101/stow.git}"
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
STATE_DIR="${S6C_STATE_DIR:-$HOME/.local/state/s6c}"
STAMP="$STATE_DIR/build"
TS="$(date -u +%Y%m%dT%H%M%SZ)"
PRESERVE_DIR="$STATE_DIR/preserved/$TS"
PRESERVED_COUNT=0

STRICT=no
PULL=yes
ARGS=("$@")
while [ $# -gt 0 ]; do
    case "$1" in
        --strict)   STRICT=yes ;;
        --no-pull)  PULL=no ;;
        --help|-h)  sed -n '2,12p' "$0"; exit 0 ;;
        *)          echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

# --- Phase A: standalone -------------------------------------------------------
if [ -z "${S6C_INSTALL_PHASE_B:-}" ]; then
    a_say()  { printf '   %s\n' "$*"; }
    a_head() { printf '\n== %s ==\n' "$*"; }
    a_die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

    [ "$(id -u)" -eq 0 ] && a_die "run this as your normal user, not root."

    # Keep this list in step with `require_cmds git stow` in Phase B.
    bootstrap_missing=""
    for c in git stow; do
        command -v "$c" >/dev/null 2>&1 || bootstrap_missing="$bootstrap_missing $c"
    done
    if [ -n "$bootstrap_missing" ]; then
        a_head "Installing bootstrap prerequisites:$bootstrap_missing"
        sudo apt-get update || a_say "apt update reported an error - continuing."
        # shellcheck disable=SC2086 # deliberate word splitting: a space-separated list
        sudo apt-get install -y $bootstrap_missing \
            || a_die "could not install:$bootstrap_missing"
    fi

    if ssh -T -o BatchMode=yes -o ConnectTimeout=5 \
            -o StrictHostKeyChecking=accept-new git@github.com 2>&1 |
            grep -q "successfully authenticated"; then
        REPO_URL="$REPO_SSH"
        a_say "GitHub SSH key detected - using the SSH remote."
    else
        REPO_URL="$REPO_HTTPS"
        a_say "No usable GitHub SSH key - using the HTTPS remote."
    fi

    keep() {
        # Copy a repo-relative path into the preserve directory, mirroring its path.
        local rel="$1" src="$DOTFILES_DIR/$1"
        [ -e "$src" ] || return 0
        mkdir -p "$PRESERVE_DIR/$(dirname "$rel")"
        cp -a "$src" "$PRESERVE_DIR/$rel" 2>/dev/null || return 0
        PRESERVED_COUNT=$((PRESERVED_COUNT + 1))
    }

    if [ -e "$DOTFILES_DIR" ] && [ ! -d "$DOTFILES_DIR/.git" ]; then
        a_head "Moving a non-git ~/.dotfiles aside"
        mkdir -p "$PRESERVE_DIR"
        mv "$DOTFILES_DIR" "$PRESERVE_DIR/dotfiles-not-a-git-checkout" \
            || a_die "could not move $DOTFILES_DIR aside."
        a_say "kept at $PRESERVE_DIR/dotfiles-not-a-git-checkout"
    fi

    if [ ! -d "$DOTFILES_DIR/.git" ]; then
        a_head "Cloning the build"
        git clone "$REPO_URL" "$DOTFILES_DIR" || a_die "clone failed."
    elif [ "$PULL" = yes ]; then
        a_head "Bringing $DOTFILES_DIR to the latest build"
        git -C "$DOTFILES_DIR" remote set-url origin "$REPO_URL" 2>/dev/null || true

        if [ "$(git -C "$DOTFILES_DIR" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
            a_say "shallow clone - fetching full history so state can be read"
            git -C "$DOTFILES_DIR" fetch --unshallow --quiet origin 2>/dev/null || true
        fi
        git -C "$DOTFILES_DIR" fetch --quiet --prune origin \
            || a_die "cannot reach GitHub. Check the network and re-run."

        dirty="$(git -C "$DOTFILES_DIR" status --porcelain --untracked-files=no)"
        if [ -n "$dirty" ]; then
            if [ "$STRICT" = yes ]; then
                printf '%s\n' "$dirty" >&2
                a_die "--strict: local changes above. Commit or stash them, then re-run."
            fi
            while IFS= read -r rel; do
                [ -n "$rel" ] || continue
                case "$rel" in install_programs/*) continue ;; esac
                keep "$rel"
            done < <(git -C "$DOTFILES_DIR" diff --name-only HEAD)
            [ "$PRESERVED_COUNT" -gt 0 ] && a_say "set aside $PRESERVED_COUNT locally-changed file(s)"
        fi

        while IFS= read -r rel; do
            [ -n "$rel" ] || continue
            if [ -e "$DOTFILES_DIR/$rel" ] &&
               ! git -C "$DOTFILES_DIR" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then
                keep "$rel" && rm -rf "${DOTFILES_DIR:?}/$rel"
            fi
        done < <(git -C "$DOTFILES_DIR" diff --name-only --diff-filter=A HEAD origin/main 2>/dev/null)

        ahead="$(git -C "$DOTFILES_DIR" rev-list --count origin/main..HEAD 2>/dev/null || echo 0)"
        if [ "${ahead:-0}" -gt 0 ]; then
            if [ "$STRICT" = yes ]; then
                a_die "--strict: $ahead local commit(s) not on origin. Push or drop them, then re-run."
            fi
            git -C "$DOTFILES_DIR" branch "s6c-local-$TS" >/dev/null 2>&1 || true
            a_say "$ahead local commit(s) kept on branch s6c-local-$TS"
        fi

        git -C "$DOTFILES_DIR" reset --hard --quiet origin/main \
            || a_die "could not converge on origin/main."
        a_say "now at $(git -C "$DOTFILES_DIR" log --oneline -1)"
    fi

    NEXT="$DOTFILES_DIR/install_programs/install_wsl.sh"
    [ -f "$NEXT" ] || a_die "$NEXT not found after the update."
    chmod +x "$NEXT" 2>/dev/null || true
    exec env S6C_INSTALL_PHASE_B=1 \
             S6C_PRESERVE_DIR="$PRESERVE_DIR" \
             S6C_PRESERVED_COUNT="$PRESERVED_COUNT" \
             S6C_TS="$TS" \
             bash "$NEXT" "${ARGS[@]}"
fi

# --- Phase B: in-repo ----------------------------------------------------------
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$HERE/lib/common.sh"
# shellcheck source=lib/oakford-ca.sh
. "$HERE/lib/oakford-ca.sh"
# shellcheck source=lib/node.sh
. "$HERE/lib/node.sh"
# shellcheck source=lib/devtools.sh
. "$HERE/lib/devtools.sh"

PRESERVE_DIR="${S6C_PRESERVE_DIR:-$PRESERVE_DIR}"
PRESERVED_COUNT="${S6C_PRESERVED_COUNT:-0}"
TS="${S6C_TS:-$TS}"
GIT_IDENTITY_SET=yes

# Desktop, compositor and GUI assets excluded when stowing into a WSL terminal home.
WSL_STOW_IGNORES=(
    '--ignore=\.config/(niri|hypr|DankMaterialShell|danksearch|alacritty|dunst|rofi|xfce4)$'
    '--ignore=\.local/share/(backgrounds|fonts|rofi|s6c|xfce4)$'
    '--ignore=\.local/bin/dank-lock\.sh$'
    '--ignore=\.bash_x11$'
)

wsl_apt_setup() {
    sudo rm -f /etc/apt/apt.conf.d/99no-recommends
    echo 'DPkg::Lock::Timeout "600";' | write_root_file /etc/apt/apt.conf.d/99lock-timeout
    apt_update
    apt_install ca-certificates curl wget gnupg libnss3-tools software-properties-common
    if have_cmd add-apt-repository; then
        sudo add-apt-repository -y restricted || warn "could not enable restricted repository."
        sudo add-apt-repository -y multiverse || warn "could not enable multiverse repository."
        apt_update
    fi
}

wsl_oakford_ca() {
    # Must run before any third-party HTTPS download (GitHub CLI, Yazi, nvm, yt-dlp, Claude Code).
    install_oakford_ca
}

wsl_packages() {
    if gh_apt_source; then
        apt_update
    fi
    apt_install_list "$WSL_PKG_LIST"
}

wsl_yazi() {
    install_yazi
}

wsl_node() {
    install_node_lts
}

wsl_devtools() {
    install_tpm
    install_claude_code
    install_yt_dlp
    install_yt_dlp_timer
}

wsl_dotfiles() {
    local removed=0 link rel f conflicts

    section "Removing links the old layout created"
    for link in "$HOME/install_programs" "$HOME/README.md" "$HOME/_archive"; do
        if [ -L "$link" ]; then rm -v "$link"; removed=$((removed + 1)); fi
    done
    while IFS= read -r link; do
        rm -v "$link"; removed=$((removed + 1))
    done < <(find "$HOME" "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/share" -maxdepth 1 -xtype l -lname '*.dotfiles*' 2>/dev/null)
    log "removed $removed stale link(s)"

    section "Moving aside real files the repo now owns"
    for rel in yazi starship.toml; do
        if [ -e "$HOME/.config/$rel" ] && [ ! -L "$HOME/.config/$rel" ]; then
            mv -v "$HOME/.config/$rel" "$HOME/.config/$rel.pre-stow.bak"
        fi
    done
    while IFS= read -r f; do
        case "$f" in
            .bash_x11|.editorconfig|.gitattributes|.gitignore|.gitmodules|.shellcheckrc|.stow-local-ignore)
                continue ;;
        esac
        if [ -f "$HOME/$f" ] && [ ! -L "$HOME/$f" ]; then
            mv -v "$HOME/$f" "$HOME/$f.pre-stow.bak"
        fi
    done < <(find "$DOTFILES_DIR" -maxdepth 1 -type f -name '.*' -printf '%f\n')

    section "Restowing (WSL terminal subset)"
    # Pre-create target subdirectories so GNU Stow does not fold .config or .local
    # into a single directory symlink, which would bypass the --ignore exclusions.
    mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/share"
    conflicts="$( (cd "$DOTFILES_DIR" && stow -t "$HOME" "${WSL_STOW_IGNORES[@]}" -n -R .) 2>&1 \
        | grep -v 'in simulation mode' || true )"
    if [ -n "$conflicts" ]; then
        warn "stow reported conflicts:"
        printf '%s\n' "$conflicts" | sed 's/^/    /' >&2
        die "resolve the above, then re-run install_wsl.sh."
    fi
    (cd "$DOTFILES_DIR" && stow -t "$HOME" "${WSL_STOW_IGNORES[@]}" -R .)
    log "restowed from $(git -C "$DOTFILES_DIR" log --oneline -1)"
}

wsl_git_identity() {
    if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
        log "Generating a per-machine SSH key..."
        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"
        ssh-keygen -t ed25519 -N "" -C "$(id -un)@$(hostname)" -f "$HOME/.ssh/id_ed25519" >/dev/null
    fi

    if github_ssh_works; then
        log "GitHub SSH key authenticates - using the SSH remote."
        set_origin_protocol ssh "$DOTFILES_DIR" || warn "could not set origin to SSH."
    else
        log "No GitHub-registered SSH key - staying on the HTTPS remote."
        set_origin_protocol https "$DOTFILES_DIR" || warn "could not set origin to HTTPS."
        if have_cmd gh && gh auth status -h github.com >/dev/null 2>&1; then
            gh auth setup-git -h github.com >/dev/null 2>&1 \
                && log "   gh is authorised - set as the git credential helper." \
                || warn "'gh auth setup-git' failed - HTTPS push will ask for a username."
        fi
    fi

    [ -n "$(git config --global user.email 2>/dev/null || true)" ] || GIT_IDENTITY_SET=no
}

wsl_check_and_stamp() {
    local left
    section "Check"
    left="$(find "$HOME" "$HOME/.config" "$HOME/.local/bin" -maxdepth 1 -xtype l -lname '*.dotfiles*' 2>/dev/null || true)"
    [ -z "$left" ] && log "no dangling dotfiles links" || warn "still dangling: $left"
    [ -e "$HOME/install_programs" ] && warn "$HOME/install_programs still exists" || log "$HOME/install_programs gone"
    ls -d "$HOME"/.config/*.pre-stow.bak "$HOME"/.*.pre-stow.bak 2>/dev/null | sed 's/^/moved aside: /' || true

    mkdir -p "$STATE_DIR"
    {
        echo "commit=$(git -C "$DOTFILES_DIR" rev-parse HEAD 2>/dev/null || echo unknown)"
        echo "date=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "mode=wsl"
        echo "script=install_wsl.sh"
        if [ "$PRESERVED_COUNT" -gt 0 ]; then
            echo "preserved=$PRESERVE_DIR"
        else
            echo "preserved=-"
        fi
    } > "$STAMP"
    log "build stamp written to $STAMP"

    if [ "$PRESERVED_COUNT" -gt 0 ]; then
        warn "$PRESERVED_COUNT of your changed file(s) were replaced by the repo version."
        warn "Your copies are safe in $PRESERVE_DIR"
    fi
    if [ "$GIT_IDENTITY_SET" = no ]; then
        echo ""
        echo "  Git identity is not set yet:"
        echo "    git config --global user.name 'Your Name'"
        echo "    git config --global user.email 'you@example.com'"
        echo "    gh auth login   (or add ~/.ssh/id_ed25519.pub at github.com/settings/keys)"
    fi
    log "done. Open a new terminal to pick up the shell changes."
}

main() {
    require_not_root
    require_cmds git stow
    if [ -t 0 ]; then
        sudo_keepalive
    fi

    section "APT sources and prerequisites"; wsl_apt_setup
    section "Oakford root CA";               wsl_oakford_ca
    section "CLI packages";                  wsl_packages
    section "Yazi";                          wsl_yazi
    section "Node.js";                       wsl_node
    section "Dev tools";                     wsl_devtools
    wsl_dotfiles
    section "Git identity and remote";       wsl_git_identity
    wsl_check_and_stamp
}

main
