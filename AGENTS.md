# AGENTS.md

Cross-platform personal dotfiles (macOS & Linux), deployed locally via **GNU Stow** and consumed on NixOS as a **Home Manager Nix flake module** (`flake.nix` → `homeManagerModules.default`).

## Structure

Each top-level package directory mirrors `$HOME` for GNU Stow and `flake.nix`:

- **Shared packages**:
  - `git/`: `.gitconfig` (includes `~/.gitconfig.local`), `.mygitignore`
  - `zsh/`: `.zshrc` and `.zsh/{aliases,check_reboots,distro,env,locales}.zsh`
  - `powerlevel10k/`: `.p10k.zsh`, `.zsh/p10k-custom.zsh`
  - `fastfetch/`: `.config/fastfetch/config.jsonc`
  - `nano/`: `.nanorc`
  - `agents/`: `.agents/AGENTS.md` (global agent rules), `.agents/skills/<skill>/SKILL.md` (cross-platform skills), `.gemini/config/skills.json`
- **OS-specific packages**:
  - `macos/`: `.zprofile`, `.zsh/macos.zsh`, `.gitconfig.local` (SSH commit signing), `.config/nix/nix.conf`, `.agents/skills/reminders-to-issues/` (Apple Reminders skill)
  - `linux/`: `.tmux.conf`, `.zsh/linux.zsh`
- **Scripts & Flake** (not Stow packages):
  - `stow-macos.sh`: stows shared + `macos` + `agents`, and symlinks `~/.agents/AGENTS.md` & `~/.agents/skills` into `~/.gemini`, `~/.config/opencode`, `~/.claude`, and `~/.codex`.
  - `stow-linux.sh`: stows shared + `linux`.
  - `flake.nix`: exposes `homeManagerModules.default` (`dotfiles.enable`, `dotfiles.packages`), consumed by `github:Zareix/nixos`.

## Commands

- **Apply on macOS**: `./stow-macos.sh`
- **Apply on Linux (non-NixOS)**: `./stow-linux.sh`
- **Validate Nix flake**: `nix flake show` (or `nix flake check`)
- **Propagate to NixOS** (after pushing): run `nix flake update dotfiles` in `~/nixos`.

## Conventions & Guardrails

- **Stow & Home Manager compatibility**: `flake.nix` recursively maps *every* file inside each listed package directory into `home.file` (without filtering). Do not place unrelated files (notes, `.DS_Store`, temporary scripts) inside Stow package directories, or they will be symlinked directly into `$HOME` on NixOS.
- **OS separation**: keep `zsh/.zshrc`, `zsh/.zsh/*`, and `git/.gitconfig` portable across macOS and Linux. Put macOS-only paths/aliases/env (Homebrew, `/Users/raphaelgc`, OrbStack, AppleScript) in `macos/.zsh/macos.zsh` and Linux-only config in `linux/.zsh/linux.zsh`.
- **Agent rules & skills**:
  - Global rules go in `agents/.agents/AGENTS.md`.
  - Cross-platform skills go in `agents/.agents/skills/<name>/SKILL.md`.
  - macOS-only skills go in `macos/.agents/skills/<name>/SKILL.md`.
- **Commits**: Conventional Commits in English (`feat(scope): ...`, `fix(scope): ...`).
