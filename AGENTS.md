# AGENTS.md

Cross-platform personal dotfiles (macOS & Linux), consumed on NixOS and macOS (`nix-darwin`) as a **Home Manager Nix flake module** (`flake.nix` → `homeManagerModules.default`).

## Structure

Each top-level package directory mirrors `$HOME` for `flake.nix`:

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
- **Flake**:
  - `flake.nix`: exposes `homeManagerModules.default` (`dotfiles.enable`, `dotfiles.packages`), consumed by `github:Zareix/nixos`.

## Commands

- **Validate Nix flake**: `nix flake show` (or `nix flake check`)
- **Propagate to macOS / NixOS** (after pushing): run `nix flake update dotfiles` in `~/nixos` (then `nh darwin switch` on macOS or `nh os switch .` on NixOS).

## Conventions & Guardrails

- **Home Manager compatibility**: `flake.nix` recursively maps *every* file inside each listed package directory into `home.file` (without filtering). Do not place unrelated files (notes, `.DS_Store`, temporary scripts) inside package directories, or they will be symlinked directly into `$HOME`.
- **OS separation**: keep `zsh/.zshrc`, `zsh/.zsh/*`, and `git/.gitconfig` portable across macOS and Linux. Put macOS-only paths/aliases/env (Homebrew, `/Users/raphaelgc`, OrbStack, AppleScript) in `macos/.zsh/macos.zsh` and Linux-only config in `linux/.zsh/linux.zsh`.
- **Agent rules & skills**:
  - Global rules go in `agents/.agents/AGENTS.md`.
  - Cross-platform skills go in `agents/.agents/skills/<name>/SKILL.md`.
  - macOS-only skills go in `macos/.agents/skills/<name>/SKILL.md`.
- **Commits**: Conventional Commits in English (`feat(scope): ...`, `fix(scope): ...`).
