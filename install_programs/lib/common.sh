#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
[ -n "${S6C_COMMON_LOADED:-}" ] && return 0
S6C_COMMON_LOADED=1

[ -n "${S6C_NO_STRICT:-}" ] || set -Eeuo pipefail

S6C_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="$(dirname "$S6C_LIB_DIR")"
DOTFILES_DIR="$(dirname "$INSTALL_DIR")"
PKG_LIST="$INSTALL_DIR/niri_programs_to_install.txt"
WSL_PKG_LIST="$INSTALL_DIR/wsl_programs_to_install.txt"

OAKFORD_CA_URL="https://oakfordhelp.co.uk/oakford.crt"
OAKFORD_CA_PATH="/usr/local/share/ca-certificates/oakford.crt"
OAKFORD_SHA256="70:0D:4D:BA:40:46:29:25:31:7F:9E:C3:33:D5:D7:52:D4:C6:B5:C9:A1:BD:7B:27:BA:B7:12:5C:9C:13:C5:A3"
S6C_SSID="S6C"
S6C_PSK_DEFAULT='!BY0D!S6C'
NVM_VERSION="v0.40.3"
# Ubuntu 26.04 ships rclone 1.60.1 (2022). Checksums from downloads.rclone.org/v<version>/SHA256SUMS.
RCLONE_VERSION="1.75.1"
RCLONE_DEB_SHA256_amd64="09c9f7606ed9e31eecc1eec26a89992cf2931a8d2d1a5f0ae2bb1c11630ffb15"
RCLONE_DEB_SHA256_arm64="773f3a76615f91f7d4654183a537afddce3343c8d99ac1d74984f060f2ade2d9"
NVM_HOME="$HOME/.nvm"
YTDLP_URL="https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp"
# Dank Linux became Dux Labs in DMS 2.1 (Nov 2026): the PPAs moved owner and four
# packages were renamed. The old names survive as transitional packages that never
# upgrade, so every list below uses the new names. Pairs are old:new, taken from
# renamedPackages in duxlabs-dev/dux-shell core/internal/distros/base.go.
GREETER_PPA="ppa:duxlabs/dux-repo"
DUX_PPA_OWNER="duxlabs"
LEGACY_DANK_PPA_OWNER="avengemedia"
DUX_RENAMES="dms-greeter:dux-greeter danksearch:dux-search dankcalendar-git:dux-calendar-git dgop:dux-gop"
DMS_LIVE_SAFE_PKGS="dux-greeter"
DMS_SESSION_PKGS="dms quickshell dux-gop dux-search dux-calendar-git"
GREETD_GPU_WAIT="/etc/systemd/system/greetd.service.d/wait-for-gpu.conf"
GDM_GREETER_GPUS="1002:15e7"
GREETER_STALE_HINT="no greeter sync command on this machine - /usr/bin/dms-greeter is the old launcher wrapper, which has no subcommands. Upgrade it with 'sudo apt update && sudo apt install dux-greeter' ($GREETER_PPA), then run 'dms-greeter sync'."
TPM_REPO="https://github.com/tmux-plugins/tpm"
CLAUDE_INSTALL_URL="https://claude.ai/install.sh"
CHROME_KEY_URL="https://dl.google.com/linux/linux_signing_key.pub"
CHROME_KEYRING="/usr/share/keyrings/google-chrome-keyring.gpg"
CHROME_REPO_LINE="deb [arch=amd64 signed-by=$CHROME_KEYRING] http://dl.google.com/linux/chrome/deb/ stable main"
YAZI_KEY_URL="https://yazi-rs.github.io/builds/yazi-keyring.gpg"
YAZI_KEYRING="/usr/share/keyrings/yazi-keyring.gpg"
YAZI_SOURCE="/etc/apt/sources.list.d/yazi.list"
YAZI_REPO_LINE="deb [arch=amd64 signed-by=$YAZI_KEYRING] https://yazi-rs.github.io/builds/ stable main"
# Ubuntu 26.04 ships gh 2.46.0 (early 2024), whose 'gh pr edit' fails on every
# repository since GitHub retired Projects (classic). GitHub's own repo is current.
# The fingerprint is the signing key published in docs/install_linux.md of cli/cli.
GH_KEY_URL="https://cli.github.com/packages/githubcli-archive-keyring.gpg"
GH_KEY_FPR="7F38BBB59D064DBCB3D84D725612B36462313325"
GH_KEYRING="/etc/apt/keyrings/githubcli-archive-keyring.gpg"
GH_SOURCE="/etc/apt/sources.list.d/github-cli.list"
GH_REPO_URL="https://cli.github.com/packages"
DANKINSTALL_URL="https://install.duxlabs.dev"
FLATHUB_URL="https://flathub.org/repo/flathub.flatpakrepo"
S6C_WALLPAPER="/usr/share/backgrounds/s6c/ladybird.jpg"
S6C_WM_FILE="$HOME/.local/state/s6c/wm"
if [ -z "${S6C_WM:-}" ] && [ -r "$S6C_WM_FILE" ]; then
    S6C_WM="$(head -1 "$S6C_WM_FILE" | tr -d '[:space:]')"
fi
S6C_WM="${S6C_WM:-niri}"
HYPR_PPA="ppa:cppiber/hyprland"
HYPR_PPA_ORIGIN="LP-PPA-cppiber-hyprland"
HYPR_PKGS="hyprland hyprland-guiutils xdg-desktop-portal-hyprland xwayland"
HYPR_PIN="/etc/apt/preferences.d/s6c-hyprland.pref"
HYPR_UWSM_ENTRY="/usr/share/wayland-sessions/hyprland-uwsm.desktop"
HYPR_MACHINE_LUA="$HOME/.config/hypr/dms/s6c-machine.lua"
GNOME_DIR="$INSTALL_DIR/gnome"
DCONF_PROFILE="/etc/dconf/profile/user"
DCONF_KEYFILE="/etc/dconf/db/local.d/20-s6c-keybindings"
GNOME_KEYS_BIN="/usr/local/bin/s6c-gnome-keys"
GREETER_MEMORY="/var/cache/dms-greeter/.local/state/memory.json"

if [ -t 2 ]; then
    C_R=$'\033[31m'; C_G=$'\033[32m'; C_Y=$'\033[33m'; C_B=$'\033[34m'; C_0=$'\033[0m'
else
    C_R=""; C_G=""; C_Y=""; C_B=""; C_0=""
fi

log()     { printf '%s\n' "$*"; }
section() { printf '\n%s== %s ==%s\n' "$C_B" "$*" "$C_0"; }
warn()    { printf '%sWARNING:%s %s\n' "$C_Y" "$C_0" "$*" >&2; }
die()     { printf '%sERROR:%s %s\n' "$C_R" "$C_0" "$*" >&2; exit 1; }

on_error() {
    local rc=$?
    printf '%sERROR:%s %s:%s: "%s" exited %s\n' "$C_R" "$C_0" \
        "${BASH_SOURCE[1]:-?}" "${BASH_LINENO[0]:-?}" "$BASH_COMMAND" "$rc" >&2
}
[ -n "${S6C_NO_STRICT:-}" ] || trap on_error ERR

S6C_CLEANUP=()
add_cleanup() { S6C_CLEANUP+=("$1"); }
run_cleanup() {
    local c
    for c in ${S6C_CLEANUP[@]+"${S6C_CLEANUP[@]}"}; do eval "$c" || true; done
}
trap run_cleanup EXIT

have_cmd() { command -v "$1" >/dev/null 2>&1; }
wm_is_hyprland() { [ "$S6C_WM" = hyprland ]; }
hypr_reload_if_running() { if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && have_cmd hyprctl; then hyprctl reload >/dev/null 2>&1 || true; fi; }
session_name() { if wm_is_hyprland; then printf 'hyprland'; else printf 'niri'; fi; }
require_valid_wm() {
    case "$S6C_WM" in
        niri|hyprland) ;;
        *) die "S6C_WM must be niri or hyprland (got '$S6C_WM')." ;;
    esac
}
pkg_installed() { dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed'; }
pkg_version() { dpkg-query -W -f='${Version}' "$1" 2>/dev/null; }
pkg_candidate() { LC_ALL=C apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {c=$2} END {print c}'; }
pkg_behind() {
    local inst cand
    inst="$(pkg_version "$1")" || return 1
    cand="$(pkg_candidate "$1")"
    [ -n "$inst" ] && [ -n "$cand" ] && [ "$cand" != "(none)" ] || return 1
    dpkg --compare-versions "$inst" lt "$cand"
}
is_root() { [ "$(id -u)" -eq 0 ]; }
require_not_root() { is_root && die "run this as your normal user, not root."; return 0; }
require_cmds() { local c; for c in "$@"; do have_cmd "$c" || die "$c is required but not installed."; done; }

greeter_sync_cmd() {
    local help=""
    if have_cmd dms-greeter; then
        help="$(dms-greeter --help 2>&1 || true)"
        case "$help" in
            *"Available Commands:"*sync*) printf '%s\n' dms-greeter sync; return 0 ;;
        esac
    fi
    if have_cmd dms && dms greeter --help >/dev/null 2>&1; then
        printf '%s\n' dms greeter sync
        return 0
    fi
    return 1
}

sudo_keepalive() {
    sudo true
    while true; do sudo -n true; sleep 60; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
    add_cleanup "kill $! 2>/dev/null"
}

# The lists lock is not covered by the DPkg::Lock::Timeout s01 installs -- that
# governs the dpkg locks, and apt has no equivalent for /var/lib/apt/lists/lock.
# apt-daily.timer firing mid-build is enough to lose it (dell-ubuntu, 22 Sep 2026),
# and apt-get gives up instantly, so retry. Always returns 0: callers run under
# `set -e` and a stale index is a warning, not a reason to stop the build.
apt_update() {
    local attempt rc out
    out="$(mktemp)"
    add_cleanup "rm -f '$out'"
    for attempt in 1 2 3 4; do
        rc=0
        sudo apt-get update 2>&1 | tee "$out" || rc=$?
        [ "$rc" -eq 0 ] && return 0
        if ! grep -qE 'Could not get lock|Unable to lock' "$out"; then
            warn "apt update reported an error (often a post-invoke hook, not the index) - continuing."
            return 0
        fi
        [ "$attempt" -lt 4 ] || break
        warn "apt update lost a lock race (attempt $attempt of 4) - retrying in ${S6C_APT_RETRY_SLEEP:-15}s."
        sleep "${S6C_APT_RETRY_SLEEP:-15}"
    done
    warn "apt update could not get the lists lock after 4 tries - THE INDEX WAS NOT REFRESHED."
    return 0
}
apt_install() { sudo apt-get install -y "$@"; }
apt_install_soft() { sudo apt-get install -y "$@" || warn "could not install: $*"; }

# Adds GitHub's apt repository for gh. Returns 1, writing nothing, when the key
# cannot be fetched or is not the pinned one, so the build carries on with gh
# from Ubuntu's archive. The caller runs apt_update afterwards.
gh_apt_source() {
    local key
    key="$(mktemp)"
    add_cleanup "rm -f '$key'"
    if ! curl -fsSL "$GH_KEY_URL" -o "$key"; then
        warn "could not fetch the GitHub CLI signing key - gh comes from Ubuntu's archive."
        return 1
    fi
    if ! gpg --show-keys --with-colons "$key" 2>/dev/null | grep -q "^fpr:*$GH_KEY_FPR:"; then
        warn "the GitHub CLI signing key does not match the pinned fingerprint - gh comes from Ubuntu's archive."
        return 1
    fi
    if ! sudo install -D -m 0644 "$key" "$GH_KEYRING"; then
        warn "could not install the GitHub CLI signing key - gh comes from Ubuntu's archive."
        return 1
    fi
    printf 'deb [arch=%s signed-by=%s] %s stable main\n' "$(dpkg --print-architecture)" "$GH_KEYRING" "$GH_REPO_URL" \
        | write_root_file "$GH_SOURCE"
}

dux_ppa_present() { grep -rqsF "/$DUX_PPA_OWNER/$1/ubuntu" /etc/apt/sources.list.d/; }

# Move the Dank Linux PPAs to their Dux Labs successors, as `dms migrate dux` does,
# without its package swap (section 5B decides what is safe to install live). The old
# sources go only once every successor is in, so a Launchpad outage leaves a machine
# on the old PPAs rather than on none. A machine whose old sources were removed by
# hand still gets the successors while dms is installed. Caller runs apt_update.
dux_ppa_migrate() {
    local project ppa
    local -a legacy=() successors=() sources=()
    for project in dms dms-git danklinux; do
        mapfile -t sources < <(grep -rlsF "/$LEGACY_DANK_PPA_OWNER/$project/ubuntu" /etc/apt/sources.list.d/ || true)
        [ "${#sources[@]}" -gt 0 ] || continue
        legacy+=("${sources[@]}")
        if [ "$project" = danklinux ]; then successors+=(dux-repo); else successors+=("$project"); fi
    done
    if [ "${#successors[@]}" -eq 0 ] && pkg_installed dms; then
        successors=(dms dux-repo)
    fi
    for project in "${successors[@]}"; do
        dux_ppa_present "$project" && continue
        ppa="ppa:$DUX_PPA_OWNER/$project"
        if ! sudo add-apt-repository -y -n "$ppa"; then
            warn "could not add $ppa (is Launchpad down?) - the old Dank PPAs stay until the next run."
            return 1
        fi
        log "added $ppa"
    done
    if [ "${#legacy[@]}" -gt 0 ]; then
        sudo rm -f -- "${legacy[@]}"
        log "removed the old Dank PPA sources: ${legacy[*]##*/}"
    fi
    return 0
}

apt_install_list() {
    local list="$1"
    [ -f "$list" ] || die "$list not found."
    if ! grep -vE '^\s*(#|$)' "$list" | awk '{print $1}' | xargs -r sudo apt-get install -y; then
        warn "bulk install failed - retrying one package at a time to isolate the bad one."
        grep -vE '^\s*(#|$)' "$list" | awk '{print $1}' | xargs -r -n1 sudo apt-get install -y || true
    fi
}

write_root_file() {
    local path="$1" mode="${2:-0644}"
    sudo install -d -m 0755 "$(dirname "$path")"
    sudo tee "$path" >/dev/null
    sudo chmod "$mode" "$path"
}

# Does this machine's SSH key authenticate to GitHub?
#
# The output is captured rather than piped, deliberately. `ssh -T git@github.com`
# exits 1 even on success ("does not provide shell access"), and this file sets
# pipefail, so `ssh ... | grep -q` would report failure on a perfectly good key.
# bootstrap.sh carries its own copy of this test because it is piped to bash
# before this repo exists; it survives on `set -e` without pipefail. Keep the
# two in step.
github_ssh_works() {
    local out
    out="$(ssh -T -o BatchMode=yes -o ConnectTimeout=5 \
        -o StrictHostKeyChecking=accept-new git@github.com 2>&1 || true)"
    case "$out" in *"successfully authenticated"*) return 0 ;; esac
    return 1
}

# Move origin between the SSH and HTTPS forms, keeping owner/repo as they are.
# Anything that is not a github.com remote is left untouched.
set_origin_protocol() {
    local want="$1" dir="$2" url path new
    url="$(git -C "$dir" remote get-url origin 2>/dev/null)" || return 1
    case "$url" in
        git@github.com:*)     path="${url#git@github.com:}" ;;
        https://github.com/*) path="${url#https://github.com/}" ;;
        *) echo "   origin is not a github.com remote ($url) - left alone"; return 0 ;;
    esac
    path="${path%.git}"
    case "$want" in
        ssh)   new="git@github.com:${path}.git" ;;
        https) new="https://github.com/${path}.git" ;;
        *) return 1 ;;
    esac
    if [ "$url" = "$new" ]; then
        echo "   origin already $want ($url)"
        return 0
    fi
    git -C "$dir" remote set-url origin "$new"
    echo "   origin $url -> $new"
}

json_set_default() {
    local file="$1" key="$2" value="$3"
    mkdir -p "$(dirname "$file")"
    python3 - "$file" "$key" "$value" <<'PYEOF'
import json, os, sys
path, key, value = sys.argv[1:4]
try:
    with open(path) as fh:
        data = json.load(fh)
except (FileNotFoundError, ValueError):
    data = {}
if not isinstance(data, dict):
    sys.exit(0)
if data.get(key):
    print(f"   {key} already set ({data[key]}) - left alone")
    sys.exit(0)
if value in ("true", "false"):
    value = value == "true"
data[key] = value
tmp = path + ".tmp"
with open(tmp, "w") as fh:
    json.dump(data, fh, indent=2)
os.replace(tmp, path)
print(f"   {key} set to {value}")
PYEOF
}

# Merge a seed file's keys into a live JSON config, adding only keys the live
# file does not already have. Used for DankMaterialShell's settings.json, which
# DMS owns and rewrites: the fleet keys ship in the seed, DMS keeps everything
# else, and a value a user has already changed is never clobbered.
json_seed_defaults() {
    local seed="$1" file="$2"
    [ -f "$seed" ] || { echo "   seed $seed missing - skipped"; return 1; }
    mkdir -p "$(dirname "$file")"
    python3 - "$seed" "$file" <<'PYEOF'
import json, os, sys
seed_path, path = sys.argv[1:3]
with open(seed_path) as fh:
    seed = json.load(fh)
try:
    with open(path) as fh:
        data = json.load(fh)
except (FileNotFoundError, ValueError):
    data = {}
if not isinstance(data, dict):
    print(f"   {path} is not a JSON object - left alone")
    sys.exit(0)
added = [k for k in seed if k not in data]
for k in added:
    data[k] = seed[k]
if not added:
    print(f"   all {len(seed)} S6C keys already present - left alone")
    sys.exit(0)
tmp = path + ".tmp"
with open(tmp, "w") as fh:
    json.dump(data, fh, indent=2)
os.replace(tmp, path)
print(f"   seeded {len(added)} key(s): {', '.join(added)}")
PYEOF
}

# Seed the S6C keys into DankMaterialShell, by whichever route is safe.
#
# Writing settings.json directly is only correct when DMS is NOT running. DMS
# holds its settings in memory, offers no ipc "reload", and rewrites the file
# atomically on every save -- so a key written to the file underneath a live DMS
# is invisible until it restarts AND liable to be erased by the next save, which
# writes DMS's in-memory state. That save happens often: dank-lock.sh sets
# lockScreenWallpaperPath on every screen lock. So when DMS is up, go through
# ipc, which updates the live state and lets DMS persist it itself.
#
# Same semantics either route: fill gaps, never override. A key DMS reports as
# explicitly set (`settings dump`) is a deliberate choice -- by the user or by
# DMS -- and is left alone. Only unset keys are candidates.
#
# Of those candidates, one further filter. DMS persists only what differs from
# its defaults, so a seeded key whose value equals a DMS default never appears
# in the dump and would be re-sent on every run. Checking the effective value
# from `settings get` skips those. Objects compare as a subset, because DMS adds
# sub-keys of its own -- cursorSettings.dwl -- which is not a real difference.
seed_dms_settings() {
    local seed="$1" file="$2" key val live tmp dump ok=0 bad=0 failed=""
    [ -f "$seed" ] || { echo "   seed $seed missing - skipped"; return 1; }

    if ! have_cmd dms || ! timeout 5 dms ipc call settings get cornerRadius >/dev/null 2>&1; then
        echo "   DMS not running - writing settings.json directly"
        json_seed_defaults "$seed" "$file"
        return $?
    fi

    tmp="$(mktemp -t dms-live-XXXXXX)"
    dump="$(mktemp -t dms-dump-XXXXXX)"
    timeout 10 dms ipc call settings dump >"$dump" 2>/dev/null || true
    while IFS= read -r key; do
        [ -n "$key" ] || continue
        live="$(timeout 10 dms ipc call settings get "$key" 2>/dev/null || true)"
        printf '%s\t%s\n' "$key" "$live" >> "$tmp"
    done < <(python3 -c 'import json,sys;print("\n".join(json.load(open(sys.argv[1]))))' "$seed")

    while IFS="$(printf '\t')" read -r key val; do
        [ -n "$key" ] || continue
        if timeout 10 dms ipc call settings set "$key" "$val" >/dev/null 2>&1; then
            ok=$((ok + 1))
        else
            bad=$((bad + 1)); failed="$failed $key"
        fi
    done < <(python3 - "$seed" "$tmp" "$file" "$dump" <<'PYEOF'
import json, sys

def parse(raw):
    raw = raw.strip()
    if raw == "":
        return None
    try:
        return json.loads(raw)
    except ValueError:
        return raw          # `get` returns bare strings unquoted

def satisfied(want, got):
    """Is `want` already reflected in `got`? Objects compare as a subset."""
    if isinstance(want, dict):
        if not isinstance(got, dict):
            return False
        return all(k in got and satisfied(v, got[k]) for k, v in want.items())
    return want == got

seed_path, live_path, file_path, dump_path = sys.argv[1:5]
with open(seed_path) as fh:
    seed = json.load(fh)

# What DMS reports as explicitly set. Falls back to the file if dump is unusable.
try:
    with open(dump_path) as fh:
        explicit = json.load(fh)
    if not isinstance(explicit, dict):
        raise ValueError
except (FileNotFoundError, ValueError):
    try:
        with open(file_path) as fh:
            explicit = json.load(fh)
        if not isinstance(explicit, dict):
            explicit = {}
    except (FileNotFoundError, ValueError):
        explicit = {}

effective = {}
with open(live_path) as fh:
    for line in fh:
        k, _, raw = line.rstrip("\n").partition("\t")
        effective[k] = parse(raw)

for k, v in seed.items():
    if k in explicit:                       # deliberate choice - leave alone
        continue
    if satisfied(v, effective.get(k)):      # already effectively correct
        continue
    print(f"{k}\t{v if isinstance(v, str) else json.dumps(v, separators=(',', ':'))}")
PYEOF
    )
    rm -f "$tmp" "$dump"

    if [ "$ok" = 0 ] && [ "$bad" = 0 ]; then
        echo "   DMS is running - all S6C keys already set, nothing to do"
        return 0
    fi
    echo "   DMS is running - seeded through ipc, so the values are live now"
    [ "$ok" -gt 0 ] && echo "   set $ok key(s)"
    if [ "$bad" -gt 0 ]; then
        echo "   WARNING: $bad key(s) DMS would not accept over ipc:$failed"
        echo "   Log out and back in, then re-run this script to write them to the file."
        return 1
    fi
    return 0
}

hypr_setup_generated() {
    local d="$HOME/.config/hypr/dms"
    [ -d "$d" ] || { warn "$d missing - are the dotfiles stowed?"; return 0; }
    if [ ! -s "$d/colors.lua" ]; then
        printf '%s\n' "-- Theme colours. DMS rewrites this file when a theme is applied." > "$d/colors.lua"
    fi
    if [ ! -s "$d/outputs.lua" ]; then
        printf '%s\n\n%s\n' "-- Per-output monitor rules. DMS Settings > Displays writes this file." \
            'hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })' > "$d/outputs.lua"
    fi
    if [ ! -s "$d/cursor.lua" ]; then
        printf '%s\n' "-- Cursor theme overrides. DMS Settings > Cursor writes this file." > "$d/cursor.lua"
    fi
    if [ ! -s "$d/layout.lua" ]; then
        printf '%s\n' "-- Layout overrides. DMS rewrites this file when it starts." > "$d/layout.lua"
    fi
    if [ ! -s "$d/windowrules.lua" ]; then
        printf '%s\n' "-- Window rules. DMS rewrites this file when it starts." > "$d/windowrules.lua"
    fi
    detect_gpu
    if gpu_is nvidia; then
        cat > "$HYPR_MACHINE_LUA" <<'LUA'
-- Written by the installer for this machine's GPU. Not tracked.
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("NVD_BACKEND", "direct")
LUA
        log "Hyprland NVIDIA environment written to $HYPR_MACHINE_LUA"
    elif [ ! -f "$HYPR_MACHINE_LUA" ]; then
        printf '%s\n' "-- Written by the installer for this machine's GPU. Not tracked. Nothing needed here." > "$HYPR_MACHINE_LUA"
    fi
    local t="$HOME/.config/systemd/user/hyprland-session.target"
    if [ ! -f "$t" ]; then
        mkdir -p "$(dirname "$t")"
        cat > "$t" <<'UNIT'
[Unit]
Description=Hyprland Session Target
BindsTo=graphical-session.target
Before=graphical-session.target
Wants=graphical-session-pre.target
After=graphical-session-pre.target
UNIT
        systemctl --user daemon-reload 2>/dev/null || true
    fi
}

greeter_seed_session() {
    local want
    want="$(session_name).desktop"
    sudo test -d "$(dirname "$(dirname "$GREETER_MEMORY")")" 2>/dev/null || { log "   no dms-greeter cache - greeter default session not seeded"; return 0; }
    sudo python3 - "$GREETER_MEMORY" "$want" <<'PYEOF'
import json, os, sys
path, want = sys.argv[1:3]
try:
    with open(path) as fh:
        data = json.load(fh)
except (FileNotFoundError, ValueError):
    data = {}
if not isinstance(data, dict):
    data = {}
if data.get("lastSessionId") == want and data.get("lastSessionDesktopId") == want:
    print(f"   greeter default session already {want}")
    sys.exit(0)
data["lastSessionId"] = want
data["lastSessionDesktopId"] = want
os.makedirs(os.path.dirname(path), exist_ok=True)
tmp = path + ".tmp"
with open(tmp, "w") as fh:
    json.dump(data, fh, indent=2)
os.replace(tmp, path)
print(f"   greeter default session set to {want}")
PYEOF
    sudo chown -R greeter:greeter "$(dirname "$GREETER_MEMORY")" 2>/dev/null || true
}

detect_gpu() { GPU_INFO="$(lspci -nn 2>/dev/null | grep -iE 'vga|3d controller|display controller' || true)"; }
gpu_is() { printf '%s' "${GPU_INFO:-}" | grep -qiE "$1"; }
greeter_needs_gdm() {
    local id
    detect_gpu
    for id in $GDM_GREETER_GPUS; do gpu_is "$id" && return 0; done
    return 1
}

nvidia_meta_pkgs() {
    { dpkg-query -W -f '${db:Status-Abbrev} ${Package}\n' \
        'linux-modules-nvidia-*-generic-hwe-26.04' 'nvidia-driver-*' 2>/dev/null || true; } \
        | awk '$1 == "ii" {print $2}'
}
newest_installed_kernel() {
    { dpkg-query -W -f '${db:Status-Abbrev} ${Package}\n' 'linux-image-[0-9]*' 2>/dev/null || true; } \
        | awk '$1 == "ii" {sub(/^linux-image-/, "", $2); print $2}' | sort -V | tail -1
}
kernel_has_module() { modinfo -k "$1" "$2" >/dev/null 2>&1; }
nvidia_module_prebuilt() {
    local f
    f="$(modinfo -k "${1:-$(uname -r)}" -F filename nvidia 2>/dev/null)" || return 1
    [ -n "$f" ] || return 1
    dpkg -S "$(readlink -f "$f")" 2>/dev/null | grep -q '^linux-modules-nvidia-'
}

nvidia_module_guard() {
    local kernel pkg=""
    kernel="$(newest_installed_kernel)"
    [ -n "$kernel" ] || return 0
    if kernel_has_module "$kernel" nvidia; then
        log "NVIDIA module present for the newest installed kernel ($kernel)."
        return 0
    fi
    pkg="$(nvidia_meta_pkgs | sed -n 's/^\(linux-modules-nvidia-.*\)-generic-hwe-26\.04$/\1/p' | head -1)"
    if [ -n "$pkg" ]; then
        warn "kernel $kernel has no NVIDIA module - installing ${pkg}-${kernel}."
        apt_install_soft "${pkg}-${kernel}"
        if kernel_has_module "$kernel" nvidia; then
            log "NVIDIA module present for $kernel."
            return 0
        fi
    fi
    die "kernel $kernel is installed but has no NVIDIA module - the next reboot would come up with a BLACK SCREEN. If that happens, boot the previous kernel from GRUB > Advanced options. Fix: sudo apt-get install ${pkg:-linux-modules-nvidia-<version>-open}-${kernel}"
}

secure_boot_state() {
    local state=unknown
    if have_cmd mokutil; then
        case "$(mokutil --sb-state 2>&1 || true)" in
            *"SecureBoot enabled"*)  state=on ;;
            *"SecureBoot disabled"*) state=off ;;
            *"doesn't support"*|*"not supported"*) state=unsupported ;;
        esac
    fi
    if [ "$state" = unknown ] && [ -r /sys/kernel/security/lockdown ]; then
        case "$(cat /sys/kernel/security/lockdown 2>/dev/null || true)" in
            *"[none]"*)                            state=off ;;
            *"[integrity]"*|*"[confidentiality]"*) state=on ;;
        esac
    fi
    printf '%s' "$state"
}

# True if the platform advertises Low Power S0 Idle (Modern Standby). Such
# machines often still list S3/deep in /sys/power/mem_sleep but cannot resume from
# it, so deep must never be forced on them - s2idle is what the vendor validates.
# Keys on the ACPI LPS0 device PNP0D80, which Modern Standby firmware must expose,
# with the kernel's own "Low-power S0 idle used by default" line as a second
# source. Neither present means traditional S3, preserving the force-deep path.
platform_low_power_s0() {
    compgen -G '/sys/bus/acpi/devices/PNP0D80:*' >/dev/null 2>&1 && return 0
    journalctl -k -b 0 2>/dev/null | grep -qiF 'Low-power S0 idle used by default' && return 0
    dmesg 2>/dev/null | grep -qiF 'Low-power S0 idle used by default'
}

has_broadcom_wifi() { lspci -nn 2>/dev/null | grep -iE "network|wireless" | grep -qi broadcom; }
has_realtek_rtw89_hw() { lspci -nn 2>/dev/null | grep -qiE "RTL885[0-9]|Realtek.*802\\.11|802\\.11.*Realtek"; }
has_rtw89() {
    local d
    for d in /sys/bus/*/drivers/rtw89_*/; do
        [ -d "$d" ] || continue
        compgen -G "${d}[0-9]*" >/dev/null 2>&1 && return 0
    done
    lspci -k 2>/dev/null | grep -q 'Kernel driver in use: rtw89_'
}

nm_wifi_uuids_for_ssid() {
    local ssid="$1" uuid type
    while IFS=: read -r uuid type; do
        [ "$type" = "802-11-wireless" ] || continue
        [ "$(nmcli -g 802-11-wireless.ssid connection show "$uuid" 2>/dev/null)" = "$ssid" ] || continue
        printf '%s\n' "$uuid"
    done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null || true)
}

ntp_synced() { timedatectl show --property=NTPSynchronized --value 2>/dev/null | grep -q '^yes$'; }
wait_for_ntp() {
    for _ in $(seq 1 "${1:-20}"); do
        ntp_synced && return 0
        sleep 1
    done
    return 1
}

valid_hostname() { printf '%s' "$1" | grep -qE '^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$'; }
