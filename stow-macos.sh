#!/bin/sh
set -e

stow --adopt --ignore='\.DS_Store' git nano fastfetch powerlevel10k zsh
stow --adopt --no-folding --ignore='\.DS_Store' macos agents

mkdir -p "$HOME/.gemini/config"
ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.gemini/AGENTS.md"
ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.gemini/config/AGENTS.md"

if [ ! -e "$HOME/.gemini/config/skills" ] || [ -L "$HOME/.gemini/config/skills" ]; then
  ln -sfn "$HOME/.agents/skills" "$HOME/.gemini/config/skills"
fi

if [ -d "$HOME/.config/opencode" ]; then
  ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.config/opencode/AGENTS.md"
fi

if [ -d "$HOME/.claude" ]; then
  ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.claude/CLAUDE.md"
  if [ ! -e "$HOME/.claude/skills" ] || [ -L "$HOME/.claude/skills" ]; then
    ln -sfn "$HOME/.agents/skills" "$HOME/.claude/skills"
  fi
fi

if [ -d "$HOME/.codex" ]; then
  ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.codex/AGENTS.md"
fi
