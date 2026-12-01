# How to build a machine

From a blank laptop to a working niri / DankMaterialShell desktop.

**Prerequisites:** Ubuntu 26.04 Desktop, **Secure Boot disabled**, network up.
Run as your normal user — *not* root, and not with `sudo`.

---

## Route A — manual (normal case)

Install Ubuntu 26.04 Desktop as usual, log in, open a terminal and run:

```bash
bash <(wget -qO- https://raw.githubusercontent.com/cschambers2101/stow/main/install_programs/install.sh)
```

**`wget`, not `curl`.** Ubuntu 26.04.1 Desktop ships `wget` but not `curl`, so
the curl form of this line fails before it starts.

That is the whole thing, and it is the same line on a new machine and an
existing one. `install.sh` works out which it is: it clones this repo to
`~/.dotfiles` or brings an existing checkout to the latest build, then hands off
to `ubuntu_26.04_niri_install.sh`, which runs 20
numbered sections: clock, drivers, desktop base, the niri/Dank stack, packages,
dotfiles, Node, machine identity, printing. `--list` prints them; `--only 10,12`,
`--skip 16` and `--from 5` re-run part of a build on a machine that already has
the rest. Every section is safe to run twice.

**Section order matters on the school network.** Section 2A installs the
Oakford root CA, and the site firewall intercepts TLS on everything except
Ubuntu archive traffic and `oakfordhelp.co.uk`. Every download from anywhere
else — dankinstall (5), Yazi (6A), Chrome (7), Flathub (8), Node (11), yt-dlp and Claude
Code (12) — fails certificate validation until that CA is trusted, and under
`set -e` the first failure ends the install. **Do not add a third-party
download above section 2A.** It will work everywhere except on site.

Takes roughly 30–45 minutes on school wifi. **Reboot when it finishes.**

## Route B — unattended (fleet)

For building several machines from a USB stick, see
[`autoinstall/README.md`](autoinstall/README.md). Short version: write the
Ubuntu Desktop ISO to one stick with `dd`, then

```bash
./autoinstall/make-cidata.sh /dev/sdX     # ⚠️ ERASES that device
```

onto a second small stick, and boot with both plugged in. Cloud-init finds the
one labelled `CIDATA` and installs unattended, then clones and runs the same
installer.

---

## The two questions it asks

Interactively it prompts for these. Set them as environment variables first to
run unattended — each prompt is skipped when its variable is already set or
when there is no terminal:

| Variable | What it is |
|----------|------------|
| `TARGET_HOSTNAME` | Machine name |
| `PAPERCUT_SERVER` | Print server, e.g. `https://print.school.example:9174` |

```bash
TARGET_HOSTNAME='s6c-laptop-01' ./ubuntu_26.04_niri_install.sh
```

**Two compositors, your pick at the login screen.** Every build installs both
niri and Hyprland (from `ppa:cppiber/hyprland`), each with DMS on top, and the
login screen lists both. Choose whichever tiling style you prefer; the greeter
remembers the last one used, so you only choose once. `--wm hyprland` or
`--wm niri` on `install.sh` (or `S6C_WM=` for the installer) sets the machine's
*default* session, kept in `~/.local/state/s6c/wm`, and seeds it into the greeter;
it is optional. niri is never removed: the login screen itself runs on it.
Switching needs a logout, not a reboot.

```bash
bash ~/.dotfiles/install_programs/install.sh --wm hyprland
```

**School wifi is no longer one of them.** The S6C profile is written on every
build using the BYOD key, so a laptop reaches the school network without anyone
being asked. Override only for a different network or after a key change:

```bash
S6C_PSK='...' ./ubuntu_26.04_niri_install.sh     # single quotes
```

Use **single** quotes. The key contains `!`, which an interactive bash expands
as history inside double quotes (`bash: event not found`). Passing
`S6C_PSK=''` explicitly skips the profile.

---

## After the reboot — verify

Run this first. It checks about 50 things in a few seconds and exits non-zero
if anything is wrong:

```bash
bash ~/.dotfiles/install_programs/verify-install.sh
```

Run it with sudo available (or just after an install, while the credential is
still cached) to get the full set — the few checks needing root are skipped
rather than failed otherwise.

Then check these five by eye, because they are the ones a script cannot
confirm. Three of the faults found in testing were **silent**: the install
reported success and the machine looked fine.

1. **The greeter draws** — cream background, ladybird wallpaper, and a
   round person icon beside the password field. A blank or black screen means
   graphics, not greetd.
2. **Tray icons are real icons**, not grey checkerboards. Checkerboards mean
   `qt6-gtk-platformtheme` is missing.
3. **The wallpaper is the ladybird**, on both the greeter and the desktop. If
   the greeter shows a different one, the greeter sync (`dms-greeter sync`, section 10) did not run.
4. **You can lock and unlock** with `Mod+Escape`. If unlocking rejects a correct
   password, the lock screen has no PAM stack: run `dms auth resolve-lock`
   (DMS 1.6+ keeps it per user; older DMS wrote `/etc/pam.d/dankshell`).
5. **`systemctl --failed`** is empty.

**Suspend/resume** is configured, not verified, by the install — nothing can
test it over SSH. `verify-install.sh` confirms the pieces are in place (deep
sleep where the firmware has it; the rtw89 wifi sleep hook and the rclone
`rclone-sleep.service` on machines that need them). Then actually suspend the
machine once and check it comes back with wifi.

### If you see this, stop

```
ERROR: Oakford CA fingerprint did NOT match. Certificate NOT installed.
```

The install adds the Oakford **root CA** to the system trust store, so it is
fetched over HTTPS with its fingerprint pinned, and refuses to install anything
that does not match. **Do not install the certificate by hand to get past
this.** Either Oakford have re-issued it, or something is interfering. Confirm
the new fingerprint with Oakford, then update `OAKFORD_SHA256`. Internal HTTPS
sites will not be trusted until then — that is the intended behaviour, not a
bug.

Two warnings during the run are **expected and harmless**:

- `greeter auto-login sync failed: … memory.json: permission denied` — a
  group-membership race. It self-heals on first login.
- `dsearch.service does not exist` — from `danksearch`. Cosmetic.
- `Failed to handle gdm3: gdm3 is still in state 'alias'` — dankinstall (DMS
  1.6) objecting to Ubuntu's gdm3→gdm alias after we already disabled gdm. It
  re-asserts greetd straight after, and `verify-install.sh` checks the result.

## Known quirks on a running niri desktop

- **Two "Files" entries in the launcher.** Nautilus stays installed because
  `xdg-desktop-portal-gnome`, which niri uses for screen sharing, depends on
  it. Section 6a hides its launcher entry with a `NoDisplay` override in
  `~/.local/share/applications/`; Nemo is the real file manager.
- **Garbled text and icons after a DMS upgrade.** Upgrading the `dms` package
  while the shell is running replaces its bundled fonts underneath it, and the
  next screen to draw new glyphs (usually the lock screen) comes out as random
  symbols. It looks like a foreign language; it is not. `dms restart` fixes it.
- **Claude Code pastes an old screenshot.** Claude Code reads the X11 clipboard
  first and only falls back to Wayland if that fails. Under niri the X11 side
  (xwayland-satellite) only updates while an X11 window is focused, so it goes
  stale. `.bash_aliases` runs `claude` with `DISPLAY` unset on Wayland so it
  always reads the Wayland clipboard.

---

## Windows Subsystem for Linux (WSL)

For a terminal-only WSL Ubuntu session (CLI tools, dotfiles, Node, Yazi, tmux,
and Oakford CA — without Dank/Dux Material Shell, window managers, GUI apps, or
hardware services):

```bash
bash <(wget -qO- https://raw.githubusercontent.com/cschambers2101/stow/main/install_programs/install_wsl.sh)
```

Re-running `bash ~/.dotfiles/install_programs/install_wsl.sh` converges on
`origin/main`, updates the CLI packages listed in
`wsl_programs_to_install.txt`, and restows only the terminal dotfiles.

---

## Where things are

| What | Where |
|------|-------|
| Live package list (desktop) | `niri_programs_to_install.txt` — **edit this one** |
| WSL terminal package list | `wsl_programs_to_install.txt` |
| Main installer | `ubuntu_26.04_niri_install.sh` |
| Shared library (constants, logging, apt, CA, Node, yt-dlp, Claude) | `lib/` — every installer sources `lib/common.sh`; the Oakford pin, the S6C key and every URL live there once |
| Entry point, install **and** update | `install.sh` — phase A is standalone on purpose, it runs before the clone exists; `bootstrap.sh`, `tidy-old.sh` and `update.sh` are permanent shims to it |
| WSL terminal entry point, install **and** update | `install_wsl.sh` — standalone Phase A + terminal-only Phase B |
| Unattended install | `autoinstall/` |
| Post-install checks | `verify-install.sh` |
| Suspend/resume fixes (rtw89 wifi, rclone mount) | `setup-suspend.sh` — run by the installer; re-run after `setup_rclone_for_google_drive.sh` |
| Chromebook / Crostini | `chromebook_setup.sh` |
| Lint (shellcheck + `bash -n`, also run by GitHub Actions) | `lint.sh` |
| Bring any machine to the latest build | `install.sh` — one command, `bash ~/.dotfiles/install_programs/install.sh`. Converges on `origin/main`, preserving anything changed locally into `~/.local/state/s6c/preserved/`, and records what it landed on in `~/.local/state/s6c/build` |
| Retired: qtile, Debian, X11 tools | `../_archive/` — kept for reference, not stowed, not linted |

The scripts carry no explanatory comments by design (Craig, 5 Sep 2026). The
reasoning behind every step — why the CA sits at 2A, why chrony needs
`authselectmode ignore`, why `enable --now` was not enough for zram — lives in
the private workspace: `projects/linux-device-build-2026/notes/installer-rationale.md`
(verbatim) and `decisions-log.md` (decisions). Decisions, research and the
rollout runbook live there too.
