# ---- UTILS ----
function detect_filenames() {
  _p9k_upglob "$1" -.
  local -i idx=$?
  if (($idx > 0)); then
    return 0
  fi
  return 1

  # for filename in "$@"; do
  #   if [ -f "$filename" ]; then
  #     return 0
  #   fi
  # done
  # return 1
}

function detect_folders() {
  # _p9k_upglob "$1" -.
  # local -i idx=$?
  # echo "DEBUG: detect_folder: idx=$idx, args=$*"
  # if (($idx > 0)); then
  #   return 0
  # fi
  # return 1
  for foldername in "$@"; do
    if [ -d "$foldername" ]; then
      return 0
    fi
  done
  return 1
}

function detect_file_extensions() {
  _p9k_upglob "$1" -.
  local -i idx=$?
  if (($idx > 0)); then
    return 0
  fi
  return 1
  # for extension in "$@"; do
  #   files=($(find ./ -maxdepth 1 -name "*.$extension"))
  #   if [ ${#files[@]} -gt 0 ]; then
  #     return 0
  #   fi
  # done
  # return 1
}

# ---- RIGHT PROMPT ----
function prompt_my_bun_version() {
  local version=""
  if detect_filenames "bun.lock*"; then
    vtemp=$(bun --version 2>/dev/null || echo "unknown")
    version="🥟 $vtemp"
  fi
  p10k segment -t "$version" -f sandybrown
}

function prompt_my_go_version() {
  local version=""
  if detect_filenames "go.mod"; then
    vtemp=$(go version 2>/dev/null | awk '{print $3}' | sed 's/go//g' || echo "unknown")
    version="🐹 $vtemp"
  fi
  p10k segment -t "$version" -f cyan
}

function prompt_my_rust_version() {
  local version=""
  if detect_filenames "Cargo.toml|Cargo.lock|rust-toolchain.toml" || detect_file_extensions "*.rs"; then
    vtemp=$(rustc --version 2>/dev/null | awk '{print $2}' || echo "unknown")
    version="🦀 $vtemp"
  fi
  p10k segment -t "$version" -f 208
}

function prompt_my_node_version() {
  local version=""
  if detect_filenames "package-lock.json|yarn.lock|pnpm-lock.yaml"; then
    vtemp=$(node --version 2>/dev/null || echo "unknown")
    version="󰎙 $vtemp"
  fi
  p10k segment -t "$version" -f green
}

function prompt_my_terraform_version() {
  local version=""
  if detect_file_extensions "*.tf"; then
    vtemp=$(tofu version -json 2>/dev/null || echo "{ \"terraform_version\": \"unknown\" }")
    version="󱁢 $(echo "$vtemp" | jq -r '.terraform_version')"
  fi
  p10k segment -t "$version" -f magenta
}

function prompt_my_docker_context() {
  local context=""
  local docker_context="${DOCKER_CONTEXT:-}"
  if [[ -z "$docker_context" && -r "$HOME/.docker/config.json" ]]; then
    local cfg
    cfg=$(<"$HOME/.docker/config.json")
    if [[ "$cfg" =~ '"currentContext"[[:space:]]*:[[:space:]]*"([^"]+)"' ]]; then
      docker_context="${match[1]}"
    fi
  fi
  if [[ -n "$docker_context" && "$docker_context" != "default" && "$docker_context" != "orbstack" ]]; then
    context="🐳/$docker_context"
  fi
  p10k segment -t "$context" -f blue
}

function prompt_my_python_version() {
  local version=""
  if detect_folders ".venv"; then
    vtemp=$(./.venv/bin/python --version 2>&1 | awk '{print $2}' || echo "unknown")
    version="🐍 $vtemp"
  elif detect_file_extensions "*.py"; then
    vtemp=$(python3 --version 2>&1 | awk '{print $2}' || echo "unknown")
    version="🐍 $vtemp"
  fi
  p10k segment -t "$version" -f magenta
}

function prompt_my_context() {
  if (( EUID == 0 )); then
    p10k segment -t "%F{red}%n%f%F{242}@%m%f"
  else
    p10k segment -t "%F{248}%n%f%F{242}@%m%f"
  fi
}

# ---- LEFT PROMPT ----
function prompt_my_distro_icon() {
  p10k segment -t "$DISTRO_ICON" -f white
}
