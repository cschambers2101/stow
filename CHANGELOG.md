# Changelog

All notable changes to this repository are documented in this file.

## 2026.12.01

- Added `install_programs/install_wsl.sh` and `install_programs/wsl_programs_to_install.txt` for terminal-only Windows Subsystem for Linux (WSL) Ubuntu sessions, omitting Dank/Dux Material Shell, window managers, GUI apps, and bare-metal hardware setup (#28).
- Extracted shared `install_yazi` into `install_programs/lib/devtools.sh` (reused by `ubuntu_26.04_niri_install.sh`) and guarded `install_yt_dlp_timer` when systemd is not running (#28).
- Added unit tests for the WSL installer and shared devtools helpers in `test/unit/install_wsl.bats` and documented WSL usage in `install_programs/INSTRUCTIONS.md` (#28).
- Simplified repository workflow documentation in `AGENTS.md`, `docs/project-profile.md`, and `docs/runbook.md` (#26, #27).
