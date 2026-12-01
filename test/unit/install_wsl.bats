#!/usr/bin/env bats
# Unit tests for install_programs/install_wsl.sh, wsl_programs_to_install.txt,
# and the shared helpers in install_programs/lib/devtools.sh.

setup() {
  load ../test_helper/common
  export S6C_NO_STRICT=1
  SCRIPT="$ROOT/install_programs/install_wsl.sh"
  PKG_LIST="$ROOT/install_programs/wsl_programs_to_install.txt"
  DEVTOOLS_LIB="$ROOT/install_programs/lib/devtools.sh"

  fakes="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$fakes"
  PATH="$fakes:$PATH"
}

# --- CLI option handling ---

@test "install_wsl.sh --help prints usage and exits 0" {
  run bash "$SCRIPT" --help
  assert_success
  assert_output --partial "install_wsl.sh"
  assert_output --partial "--strict"
  assert_output --partial "--no-pull"
}

@test "install_wsl.sh rejects desktop-only and unknown options" {
  local flag
  for flag in --wm --greeter --no-reboot --drive --bogus; do
    run bash "$SCRIPT" "$flag"
    assert_equal "$status" 2
    assert_output --partial "unknown option"
  done
}

# --- Package list ---

@test "wsl_programs_to_install.txt exists and includes core terminal tools" {
  assert_file_exists "$PKG_LIST"
  local pkg
  for pkg in git stow tmux vim fzf ripgrep starship gh jq nala btop; do
    run grep -qx "$pkg" "$PKG_LIST"
    assert_success
  done
}

@test "wsl_programs_to_install.txt excludes desktop, WM, GUI and hardware packages" {
  assert_file_exists "$PKG_LIST"
  local pkg
  for pkg in niri hyprland dms quickshell alacritty nemo grim wl-clipboard \
    swaylock fuzzel cups network-manager fwupd blueman libreoffice gimp \
    vlc obs-studio rhythmbox ttf-mscorefonts-installer fonts-inter-variable \
    qt6-svg-plugins zram-tools vim-gtk3; do
    run grep -qx "$pkg" "$PKG_LIST"
    assert_failure
  done
}

# --- Shared helpers in lib/devtools.sh ---

@test "install_yazi adds keyring and apt source on amd64 and installs yazi" {
  local keyring="$BATS_TEST_TMPDIR/usr/share/keyrings/yazi-keyring.gpg"
  local source_file="$BATS_TEST_TMPDIR/etc/apt/sources.list.d/yazi.list"
  local log_file="$BATS_TEST_TMPDIR/calls.log"

  printf '#!/usr/bin/env bash\nexec "$@"\n' >"$fakes/sudo"
  printf '#!/usr/bin/env bash\necho amd64\n' >"$fakes/dpkg"
  cat >"$fakes/wget" <<'EOF'
#!/usr/bin/env bash
out=""
while [ $# -gt 0 ]; do
  if [ "$1" = -O ]; then out="$2"; shift; fi
  shift
done
[ -n "$out" ] && echo "yazi-key-bytes" >"$out"
EOF
  cat >"$fakes/apt-get" <<EOF
#!/usr/bin/env bash
echo "apt-get \$*" >>"$log_file"
EOF
  chmod +x "$fakes/sudo" "$fakes/dpkg" "$fakes/wget" "$fakes/apt-get"

  run bash -c '. "$1"; YAZI_KEYRING="$2"; YAZI_SOURCE="$3"; YAZI_REPO_LINE="deb [arch=amd64 signed-by=$2] https://yazi-rs.github.io/builds/ stable main"; install_yazi' \
    _ "$DEVTOOLS_LIB" "$keyring" "$source_file"
  assert_success
  assert_file_exists "$keyring"
  assert_equal "$(stat -c %a "$keyring")" 644
  assert_file_contains "$source_file" "yazi-rs\.github\.io/builds/"
  assert_file_contains "$log_file" "^apt-get update$"
  assert_file_contains "$log_file" "^apt-get install -y yazi$"
}

@test "install_yazi warns and writes nothing when the signing key download fails" {
  local keyring="$BATS_TEST_TMPDIR/usr/share/keyrings/yazi-keyring.gpg"
  local source_file="$BATS_TEST_TMPDIR/etc/apt/sources.list.d/yazi.list"

  printf '#!/usr/bin/env bash\nexec "$@"\n' >"$fakes/sudo"
  printf '#!/usr/bin/env bash\necho amd64\n' >"$fakes/dpkg"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/wget"
  chmod +x "$fakes/sudo" "$fakes/dpkg" "$fakes/wget"

  run bash -c '. "$1"; YAZI_KEYRING="$2"; YAZI_SOURCE="$3"; install_yazi' \
    _ "$DEVTOOLS_LIB" "$keyring" "$source_file"
  assert_success
  assert_output --partial "yazi not installed"
  assert_file_not_exists "$keyring"
  assert_file_not_exists "$source_file"
}

@test "install_yazi skips cleanly on non-amd64 hosts" {
  local keyring="$BATS_TEST_TMPDIR/usr/share/keyrings/yazi-keyring.gpg"
  local source_file="$BATS_TEST_TMPDIR/etc/apt/sources.list.d/yazi.list"

  printf '#!/usr/bin/env bash\necho arm64\n' >"$fakes/dpkg"
  chmod +x "$fakes/dpkg"

  run bash -c '. "$1"; YAZI_KEYRING="$2"; YAZI_SOURCE="$3"; install_yazi' \
    _ "$DEVTOOLS_LIB" "$keyring" "$source_file"
  assert_success
  assert_output --partial "amd64-only"
  assert_file_not_exists "$keyring"
  assert_file_not_exists "$source_file"
}

@test "install_yt_dlp_timer skips cleanly when systemd is not running" {
  local unit_dir="$BATS_TEST_TMPDIR/systemd-units"
  local missing_run="$BATS_TEST_TMPDIR/no-systemd"
  printf '#!/usr/bin/env bash\nexec "$@"\n' >"$fakes/sudo"
  chmod +x "$fakes/sudo"
  stub systemctl 1

  run bash -c '. "$1"; S6C_SYSTEMD_RUN_DIR="$2"; S6C_SYSTEMD_UNIT_DIR="$3"; install_yt_dlp_timer' \
    _ "$DEVTOOLS_LIB" "$missing_run" "$unit_dir"
  assert_success
  assert_output --partial "systemd is not running"
  assert_file_not_exists "$BATS_TEST_TMPDIR/systemctl.calls"
  assert_file_not_exists "$unit_dir/yt-dlp-update.timer"
}

# --- Phase A standalone convergence ---

@test "Phase A refuses to run as root" {
  printf '#!/usr/bin/env bash\necho 0\n' >"$fakes/id"
  chmod +x "$fakes/id"

  run bash "$SCRIPT" --no-pull
  assert_failure
  assert_output --partial "normal user, not root"
}

@test "Phase A clones the repo and hands off to Phase B in the cloned checkout" {
  local origin="$BATS_TEST_TMPDIR/origin.git"
  local seed="$BATS_TEST_TMPDIR/seed"
  local dotfiles="$BATS_TEST_TMPDIR/dotfiles"
  local state="$BATS_TEST_TMPDIR/state"

  git init -q --bare -b main "$origin"
  git clone -q "$origin" "$seed" 2>/dev/null
  mkdir -p "$seed/install_programs"
  cat >"$seed/install_programs/install_wsl.sh" <<'EOF'
#!/usr/bin/env bash
echo "PHASE_B_RAN=${S6C_INSTALL_PHASE_B:-0} ARGS=$*"
EOF
  chmod +x "$seed/install_programs/install_wsl.sh"
  git -C "$seed" add .
  git -C "$seed" -c user.name=t -c user.email=t@example.invalid commit -q -m init
  git -C "$seed" push -q origin HEAD:main

  # Force HTTPS path (which points to our local bare repo).
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/ssh"
  chmod +x "$fakes/ssh"

  run env S6C_REPO_HTTPS="$origin" DOTFILES_DIR="$dotfiles" S6C_STATE_DIR="$state" \
    bash "$SCRIPT"
  assert_success
  assert_output --partial "PHASE_B_RAN=1"
  assert_dir_exists "$dotfiles/.git"
}

@test "Phase A --strict aborts on local modifications without resetting" {
  local origin="$BATS_TEST_TMPDIR/origin.git"
  local dotfiles="$BATS_TEST_TMPDIR/dotfiles"
  local state="$BATS_TEST_TMPDIR/state"

  git init -q --bare -b main "$origin"
  git clone -q "$origin" "$dotfiles" 2>/dev/null
  echo "original" >"$dotfiles/.bashrc"
  mkdir -p "$dotfiles/install_programs"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$dotfiles/install_programs/install_wsl.sh"
  git -C "$dotfiles" add .
  git -C "$dotfiles" -c user.name=t -c user.email=t@example.invalid commit -q -m init
  git -C "$dotfiles" push -q origin HEAD:main

  echo "dirty" >>"$dotfiles/.bashrc"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/ssh"
  chmod +x "$fakes/ssh"

  run env S6C_REPO_HTTPS="$origin" DOTFILES_DIR="$dotfiles" S6C_STATE_DIR="$state" \
    bash "$SCRIPT" --strict
  assert_failure
  assert_output --partial "--strict: local changes"
  assert_file_contains "$dotfiles/.bashrc" "^dirty$"
}

@test "Phase A converges dirty checkout, preserving user files and skipping install_programs" {
  local origin="$BATS_TEST_TMPDIR/origin.git"
  local dotfiles="$BATS_TEST_TMPDIR/dotfiles"
  local state="$BATS_TEST_TMPDIR/state"

  git init -q --bare -b main "$origin"
  git clone -q "$origin" "$dotfiles" 2>/dev/null
  echo "original" >"$dotfiles/.bashrc"
  mkdir -p "$dotfiles/install_programs"
  cat >"$dotfiles/install_programs/install_wsl.sh" <<'EOF'
#!/usr/bin/env bash
echo "PRESERVED_COUNT=${S6C_PRESERVED_COUNT:-0} PRESERVE_DIR=${S6C_PRESERVE_DIR:-}"
EOF
  chmod +x "$dotfiles/install_programs/install_wsl.sh"
  git -C "$dotfiles" add .
  git -C "$dotfiles" -c user.name=t -c user.email=t@example.invalid commit -q -m init
  git -C "$dotfiles" push -q origin HEAD:main

  echo "user-edit" >>"$dotfiles/.bashrc"
  echo "# script-edit" >>"$dotfiles/install_programs/install_wsl.sh"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/ssh"
  chmod +x "$fakes/ssh"

  run env S6C_REPO_HTTPS="$origin" DOTFILES_DIR="$dotfiles" S6C_STATE_DIR="$state" \
    bash "$SCRIPT"
  assert_success
  assert_output --partial "PRESERVED_COUNT=1"
  run grep -q "^user-edit$" "$dotfiles/.bashrc"
  assert_failure
  run find "$state/preserved" -name '.bashrc'
  assert_success
  assert_output --partial "/.bashrc"
}

# --- Phase B end-to-end with real stow ---

@test "Phase B stows only terminal dotfiles, runs CA before third-party downloads, and writes WSL stamp" {
  local fake_home="$BATS_TEST_TMPDIR/home"
  local state="$fake_home/.local/state/s6c"
  local order_log="$BATS_TEST_TMPDIR/order.log"
  local dotfiles="$fake_home/.dotfiles"
  mkdir -p "$fake_home"

  # Existing real .bashrc should be backed up before stowing.
  echo "# default wsl bashrc" >"$fake_home/.bashrc"

  # Copy the working tree into $fake_home/.dotfiles so stow runs against it safely.
  mkdir -p "$dotfiles"
  tar -C "$ROOT" --exclude=.git --exclude=test --exclude=_archive -cf - . | tar -C "$dotfiles" -xf -
  git -C "$dotfiles" init -q
  git -C "$dotfiles" add .
  git -C "$dotfiles" -c user.name=t -c user.email=t@example.invalid commit -q -m init
  git -C "$dotfiles" remote add origin https://github.com/cschambers2101/stow.git

  # Stub external/system commands and record call order.
  cat >"$fakes/sudo" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  rm|install|tee|chmod|update-ca-certificates|add-apt-repository|apt-get)
    ;;
esac
exec "$@"
EOF
  cat >"$fakes/apt-get" <<EOF
#!/usr/bin/env bash
echo "apt-get \$*" >>"$order_log"
EOF
  cat >"$fakes/add-apt-repository" <<EOF
#!/usr/bin/env bash
echo "add-apt-repository \$*" >>"$order_log"
EOF
  cat >"$fakes/update-ca-certificates" <<EOF
#!/usr/bin/env bash
echo "update-ca-certificates" >>"$order_log"
EOF
  cat >"$fakes/dpkg" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "--print-architecture" ]; then echo amd64; fi
EOF
  cat >"$fakes/wget" <<EOF
#!/usr/bin/env bash
echo "wget \$*" >>"$order_log"
case "\$*" in
  *oakford.crt*)
    echo "oakford-ca" >>"$order_log"
    exit 1
    ;;
  *yazi-keyring.gpg*)
    echo "yazi-key" >>"$order_log"
    exit 1
    ;;
  *yt-dlp*)
    echo "yt-dlp" >>"$order_log"
    exit 1
    ;;
esac
exit 1
EOF
  cat >"$fakes/curl" <<EOF
#!/usr/bin/env bash
echo "curl \$*" >>"$order_log"
case "\$*" in
  *githubcli-archive-keyring.gpg*) echo "gh-key" >>"$order_log"; exit 1 ;;
  *nvm-sh/nvm*) echo "nvm" >>"$order_log"; exit 1 ;;
  *claude.ai/install.sh*) echo "claude" >>"$order_log"; exit 1 ;;
esac
exit 1
EOF
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/ssh"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakes/gh"
  cat >"$fakes/ssh-keygen" <<'EOF'
#!/usr/bin/env bash
out=""
while [ $# -gt 0 ]; do
  if [ "$1" = -f ]; then out="$2"; shift; fi
  shift
done
if [ -n "$out" ]; then
  mkdir -p "$(dirname "$out")"
  echo "fake-key" >"$out"
  echo "ssh-ed25519 AAAA test@wsl" >"$out.pub"
fi
EOF
  # Guard: desktop/WM tools must never be called.
  local forbidden
  for forbidden in dms dms-greeter hyprctl niri flatpak reboot systemctl; do
    cat >"$fakes/$forbidden" <<EOF
#!/usr/bin/env bash
echo "FORBIDDEN: $forbidden \$*" >&2
exit 99
EOF
    chmod +x "$fakes/$forbidden"
  done
  chmod +x "$fakes/sudo" "$fakes/apt-get" "$fakes/add-apt-repository" \
    "$fakes/update-ca-certificates" "$fakes/dpkg" "$fakes/wget" \
    "$fakes/curl" "$fakes/ssh" "$fakes/gh" "$fakes/ssh-keygen"

  # Pre-create ~/.tmux/plugins/tpm so git clone is not attempted offline.
  mkdir -p "$fake_home/.tmux/plugins/tpm"

  # Redirect /etc/apt writes into temp dir via env overrides where supported,
  # and stub tee/rm/install only when targeting /etc or /usr.
  cat >"$fakes/sudo" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  */etc/*|*/usr/*)
    case "$1" in
      tee) cat >/dev/null; exit 0 ;;
      *)   exit 0 ;;
    esac
    ;;
esac
exec "$@"
EOF
  chmod +x "$fakes/sudo"

  run env HOME="$fake_home" S6C_INSTALL_PHASE_B=1 S6C_STATE_DIR="$state" \
    S6C_SYSTEMD_RUN_DIR="$BATS_TEST_TMPDIR/no-systemd" \
    bash "$dotfiles/install_programs/install_wsl.sh" --no-pull
  assert_success

  # Real .bashrc moved aside and replaced with stow symlink.
  assert_file_exists "$fake_home/.bashrc.pre-stow.bak"
  assert_symlink_to "$dotfiles/.bashrc" "$fake_home/.bashrc"
  assert_symlink_to "$dotfiles/.bash_aliases" "$fake_home/.bash_aliases"
  assert_symlink_to "$dotfiles/.bash_functions" "$fake_home/.bash_functions"
  assert_symlink_to "$dotfiles/.bash_profile" "$fake_home/.bash_profile"
  assert_symlink_to "$dotfiles/.tmux.conf" "$fake_home/.tmux.conf"
  assert_symlink_to "$dotfiles/.vimrc" "$fake_home/.vimrc"
  assert_symlink_to "$dotfiles/.gitignore_global" "$fake_home/.gitignore_global"
  assert_symlink_to "$dotfiles/.config/starship.toml" "$fake_home/.config/starship.toml"
  assert_symlink_to "$dotfiles/.config/yazi" "$fake_home/.config/yazi"
  assert_symlink_to "$dotfiles/.local/bin/create_note.sh" "$fake_home/.local/bin/create_note.sh"
  assert_symlink_to "$dotfiles/.local/share/css" "$fake_home/.local/share/css"

  # Desktop / WM / Dank configs must NOT be stowed.
  assert_not_exists "$fake_home/.config/niri"
  assert_not_exists "$fake_home/.config/hypr"
  assert_not_exists "$fake_home/.config/DankMaterialShell"
  assert_not_exists "$fake_home/.config/danksearch"
  assert_not_exists "$fake_home/.config/alacritty"
  assert_not_exists "$fake_home/.config/dunst"
  assert_not_exists "$fake_home/.config/rofi"
  assert_not_exists "$fake_home/.config/xfce4"
  assert_not_exists "$fake_home/.local/bin/dank-lock.sh"
  assert_not_exists "$fake_home/.local/share/backgrounds"
  assert_not_exists "$fake_home/.local/share/fonts"
  assert_not_exists "$fake_home/.bash_x11"

  # Build stamp records WSL mode and script name, with no wm= entry.
  assert_file_exists "$state/build"
  assert_file_contains "$state/build" "^mode=wsl$"
  assert_file_contains "$state/build" "^script=install_wsl.sh$"
  run grep -q "^wm=" "$state/build"
  assert_failure

  # Oakford CA runs before third-party downloads (GitHub CLI, Yazi, nvm, Claude Code).
  local ca_line gh_line yazi_line nvm_line claude_line
  ca_line="$(grep -n '^oakford-ca$' "$order_log" | head -1 | cut -d: -f1)"
  gh_line="$(grep -n '^gh-key$' "$order_log" | head -1 | cut -d: -f1)"
  yazi_line="$(grep -n '^yazi-key$' "$order_log" | head -1 | cut -d: -f1)"
  nvm_line="$(grep -n '^nvm$' "$order_log" | head -1 | cut -d: -f1)"
  claude_line="$(grep -n '^claude$' "$order_log" | head -1 | cut -d: -f1)"
  [ "$ca_line" -lt "$gh_line" ]
  [ "$ca_line" -lt "$yazi_line" ]
  [ "$ca_line" -lt "$nvm_line" ]
  [ "$ca_line" -lt "$claude_line" ]

  # A second run restows cleanly without conflicts or leaking desktop configs.
  run env HOME="$fake_home" S6C_INSTALL_PHASE_B=1 S6C_STATE_DIR="$state" \
    S6C_SYSTEMD_RUN_DIR="$BATS_TEST_TMPDIR/no-systemd" \
    bash "$dotfiles/install_programs/install_wsl.sh" --no-pull
  assert_success
  assert_symlink_to "$dotfiles/.bashrc" "$fake_home/.bashrc"
  assert_not_exists "$fake_home/.config/DankMaterialShell"
  assert_not_exists "$fake_home/.config/niri"
}
