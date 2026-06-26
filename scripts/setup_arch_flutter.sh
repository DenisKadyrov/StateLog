#!/usr/bin/env bash
set -euo pipefail

# Arch Linux setup for StateLog Flutter development.
# Installs system packages, Flutter, Android SDK command-line tools,
# configures shell PATH, accepts Android licenses, and prepares the project.

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_HOME="${FLUTTER_HOME:-$HOME/.local/share/flutter}"
ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
ANDROID_API="${ANDROID_API:-36}"
ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-36.0.0}"
ANDROID_NDK="${ANDROID_NDK:-28.2.13676358}"
FLUTTER_CHANNEL="${FLUTTER_CHANNEL:-stable}"
JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk}"
LOCAL_NO_PROXY="localhost,127.0.0.1,::1"
UPDATE_SHELL_RC=1
PREPARE_PROJECT=1
ACCEPT_LICENSES=1
RUN_CHECKS=1
ASSUME_YES=0

usage() {
  cat <<'USAGE'
Usage: scripts/setup_arch_flutter.sh [options]

Options:
  -y, --yes              Do not ask confirmation prompts.
  --no-shell-rc          Do not write PATH exports to shell rc file.
  --no-project           Do not run flutter create/pub/analyze/test in this repo.
  --no-licenses          Do not run sdkmanager --licenses.
  --no-checks            Skip flutter doctor/analyze/test checks.
  --android-api N        Android API level to install. Default: 36.
  --build-tools VERSION  Android build-tools version. Default: 36.0.0.
  --ndk VERSION          Android NDK version to install. Default: 28.2.13676358.
  --flutter-home PATH    Flutter SDK directory. Default: ~/.local/share/flutter.
  --android-home PATH    Android SDK directory. Default: ~/Android/Sdk.
  -h, --help             Show this help.

Environment overrides:
  FLUTTER_HOME, ANDROID_HOME, ANDROID_API, ANDROID_BUILD_TOOLS, ANDROID_NDK, FLUTTER_CHANNEL, JAVA_HOME
USAGE
}

log() {
  printf '\n==> %s\n' "$*"
}

warn() {
  printf '\nWARN: %s\n' "$*" >&2
}

die() {
  printf '\nERROR: %s\n' "$*" >&2
  exit 1
}

confirm() {
  if [[ "$ASSUME_YES" -eq 1 ]]; then
    return 0
  fi

  read -r -p "$1 [y/N] " answer
  [[ "$answer" == "y" || "$answer" == "Y" ]]
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Missing command: $1"
}

run_sudo() {
  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -y|--yes)
        ASSUME_YES=1
        shift
        ;;
      --no-shell-rc)
        UPDATE_SHELL_RC=0
        shift
        ;;
      --no-project)
        PREPARE_PROJECT=0
        shift
        ;;
      --no-licenses)
        ACCEPT_LICENSES=0
        shift
        ;;
      --no-checks)
        RUN_CHECKS=0
        shift
        ;;
      --android-api)
        ANDROID_API="${2:?Missing value for --android-api}"
        shift 2
        ;;
      --build-tools)
        ANDROID_BUILD_TOOLS="${2:?Missing value for --build-tools}"
        shift 2
        ;;
      --ndk)
        ANDROID_NDK="${2:?Missing value for --ndk}"
        shift 2
        ;;
      --flutter-home)
        FLUTTER_HOME="${2:?Missing value for --flutter-home}"
        shift 2
        ;;
      --android-home)
        ANDROID_HOME="${2:?Missing value for --android-home}"
        shift 2
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "Unknown argument: $1"
        ;;
    esac
  done
}

detect_shell_rc() {
  if [[ -n "${RC_FILE:-}" ]]; then
    printf '%s\n' "$RC_FILE"
    return
  fi

  case "${SHELL:-}" in
    */zsh) printf '%s\n' "$HOME/.zshrc" ;;
    */fish) printf '%s\n' "$HOME/.config/fish/config.fish" ;;
    *) printf '%s\n' "$HOME/.bashrc" ;;
  esac
}

write_shell_env() {
  [[ "$UPDATE_SHELL_RC" -eq 1 ]] || return 0

  local rc_file
  rc_file="$(detect_shell_rc)"
  mkdir -p "$(dirname "$rc_file")"
  touch "$rc_file"

  if grep -q 'statelog flutter env' "$rc_file"; then
    log "Shell env block already exists in $rc_file"
    write_proxy_env "$rc_file"
    return 0
  fi

  log "Writing Flutter/Android PATH to $rc_file"

  if [[ "$rc_file" == *fish/config.fish ]]; then
    cat >>"$rc_file" <<EOF

# >>> statelog flutter env >>>
set -gx FLUTTER_HOME "$FLUTTER_HOME"
set -gx ANDROID_HOME "$ANDROID_HOME"
set -gx ANDROID_SDK_ROOT "$ANDROID_HOME"
set -gx JAVA_HOME "$JAVA_HOME"
fish_add_path "\$FLUTTER_HOME/bin"
fish_add_path "\$JAVA_HOME/bin"
fish_add_path "\$ANDROID_HOME/platform-tools"
fish_add_path "\$ANDROID_HOME/cmdline-tools/latest/bin"
# <<< statelog flutter env <<<
EOF
  else
    cat >>"$rc_file" <<EOF

# >>> statelog flutter env >>>
export FLUTTER_HOME="$FLUTTER_HOME"
export ANDROID_HOME="$ANDROID_HOME"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export JAVA_HOME="$JAVA_HOME"
export PATH="\$FLUTTER_HOME/bin:\$JAVA_HOME/bin:\$ANDROID_HOME/platform-tools:\$ANDROID_HOME/cmdline-tools/latest/bin:\$PATH"
# <<< statelog flutter env <<<
EOF
  fi

  write_proxy_env "$rc_file"
}

write_proxy_env() {
  local rc_file="$1"

  if grep -q 'statelog local proxy env' "$rc_file"; then
    log "Local proxy bypass block already exists in $rc_file"
    return 0
  fi

  log "Writing localhost NO_PROXY bypass to $rc_file"

  if [[ "$rc_file" == *fish/config.fish ]]; then
    cat >>"$rc_file" <<EOF

# >>> statelog local proxy env >>>
set -gx NO_PROXY "$LOCAL_NO_PROXY,\$NO_PROXY"
set -gx no_proxy "\$NO_PROXY"
# <<< statelog local proxy env <<<
EOF
  else
    cat >>"$rc_file" <<EOF

# >>> statelog local proxy env >>>
export NO_PROXY="$LOCAL_NO_PROXY,\${NO_PROXY:-}"
export no_proxy="\$NO_PROXY"
# <<< statelog local proxy env <<<
EOF
  fi
}

ensure_arch() {
  [[ -f /etc/arch-release ]] || die "This script is intended for Arch Linux."
  need_cmd pacman
  need_cmd sudo
}

install_pacman_packages() {
  local packages=(
    base-devel
    git
    curl
    unzip
    zip
    xz
    tar
    ca-certificates
    jdk17-openjdk
    clang
    cmake
    ninja
    pkgconf
    gtk3
    libsecret
    android-tools
    android-udev
  )
  local pacman_flags=(-Syu --needed)

  log "Installing Arch packages with pacman"
  if [[ "$ASSUME_YES" -eq 1 ]]; then
    pacman_flags+=(--noconfirm)
  fi
  run_sudo pacman "${pacman_flags[@]}" "${packages[@]}"
}

resolve_flutter_home() {
  command -v flutter >/dev/null 2>&1 || return 0

  local flutter_bin resolved candidate
  flutter_bin="$(command -v flutter)"
  resolved="$(readlink -f "$flutter_bin" 2>/dev/null || printf '%s\n' "$flutter_bin")"
  candidate="$(cd "$(dirname "$resolved")/.." && pwd)"

  if [[ -f "$candidate/bin/internal/engine.version" ]]; then
    FLUTTER_HOME="$candidate"
  fi
}

install_flutter() {
  if command -v flutter >/dev/null 2>&1; then
    log "Flutter already available: $(command -v flutter)"
    resolve_flutter_home
    return 0
  fi

  log "Installing Flutter SDK to $FLUTTER_HOME"
  mkdir -p "$(dirname "$FLUTTER_HOME")"

  if [[ -d "$FLUTTER_HOME/.git" ]]; then
    git -C "$FLUTTER_HOME" fetch --depth 1 origin "$FLUTTER_CHANNEL"
    git -C "$FLUTTER_HOME" checkout "$FLUTTER_CHANNEL"
    git -C "$FLUTTER_HOME" pull --ff-only origin "$FLUTTER_CHANNEL"
  else
    git clone --depth 1 --branch "$FLUTTER_CHANNEL" https://github.com/flutter/flutter.git "$FLUTTER_HOME"
  fi

  export PATH="$FLUTTER_HOME/bin:$PATH"
  git config --global --add safe.directory "$FLUTTER_HOME" >/dev/null 2>&1 || true
  resolve_flutter_home
}

install_android_sdk() {
  export ANDROID_HOME
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  export JAVA_HOME
  export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

  mkdir -p "$ANDROID_HOME/cmdline-tools"

  if [[ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]]; then
    log "Installing Android command-line tools to $ANDROID_HOME"
    local tmp_dir repo_xml tools_zip tools_url sdkmanager_bin extracted_root
    tmp_dir="$(mktemp -d)"

    repo_xml="$tmp_dir/repository2-1.xml"
    curl -fsSL "https://dl.google.com/android/repository/repository2-1.xml" -o "$repo_xml"
    tools_zip="$(grep -Eo 'commandlinetools-linux-[0-9]+_latest\.zip' "$repo_xml" | tail -n 1)"
    [[ -n "$tools_zip" ]] || die "Could not discover Android command-line tools archive."
    tools_url="https://dl.google.com/android/repository/$tools_zip"

    curl -fL "$tools_url" -o "$tmp_dir/cmdline-tools.zip"
    unzip -q "$tmp_dir/cmdline-tools.zip" -d "$tmp_dir"
    sdkmanager_bin="$(find "$tmp_dir" -type f -path '*/bin/sdkmanager' -print -quit)"
    [[ -n "$sdkmanager_bin" ]] || die "Could not find sdkmanager in Android command-line tools archive."
    extracted_root="$(cd "$(dirname "$sdkmanager_bin")/.." && pwd)"

    rm -rf "$ANDROID_HOME/cmdline-tools/latest"
    mkdir -p "$ANDROID_HOME/cmdline-tools/latest"
    shopt -s dotglob
    mv "$extracted_root"/* "$ANDROID_HOME/cmdline-tools/latest/"
    shopt -u dotglob
    rm -rf "$tmp_dir"
  fi

  local sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
  [[ -x "$sdkmanager" ]] || die "sdkmanager was not installed correctly."

  log "Installing Android SDK packages"
  "$sdkmanager" \
    "platform-tools" \
    "platforms;android-$ANDROID_API" \
    "build-tools;$ANDROID_BUILD_TOOLS" \
    "ndk;$ANDROID_NDK" \
    "cmdline-tools;latest"

  if [[ ! -f "$ANDROID_HOME/ndk/$ANDROID_NDK/source.properties" ]]; then
    die "Android NDK $ANDROID_NDK is incomplete at $ANDROID_HOME/ndk/$ANDROID_NDK. Delete that directory and rerun this script."
  fi

  if [[ "$ACCEPT_LICENSES" -eq 1 ]]; then
    log "Accepting Android SDK licenses"
    yes | "$sdkmanager" --licenses >/dev/null || true
  fi
}

configure_android_device_access() {
  if getent group adbusers >/dev/null 2>&1; then
    local target_user="${SUDO_USER:-$USER}"
    log "Adding $target_user to adbusers for USB device access"
    run_sudo gpasswd -a "$target_user" adbusers || true
  fi

  if command -v udevadm >/dev/null 2>&1; then
    run_sudo udevadm control --reload-rules || true
    run_sudo udevadm trigger || true
  fi
}

configure_flutter() {
  export FLUTTER_HOME
  export ANDROID_HOME
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  export JAVA_HOME
  export NO_PROXY="$LOCAL_NO_PROXY,${NO_PROXY:-}"
  export no_proxy="$NO_PROXY"
  export PATH="$FLUTTER_HOME/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

  need_cmd flutter

  log "Configuring Flutter"
  flutter config --android-sdk "$ANDROID_HOME"
  flutter precache --android
}

prepare_project() {
  [[ "$PREPARE_PROJECT" -eq 1 ]] || return 0

  log "Preparing StateLog project in $PROJECT_DIR"
  cd "$PROJECT_DIR"

  if [[ ! -d android ]]; then
    flutter create --platforms=android .
  fi

  flutter pub get

  if [[ "$RUN_CHECKS" -eq 1 ]]; then
    flutter doctor -v
    flutter analyze
    flutter test
  fi
}

main() {
  parse_args "$@"
  ensure_arch

  cat <<EOF
StateLog Arch setup
  project:       $PROJECT_DIR
  flutter home:  $FLUTTER_HOME
  android home:  $ANDROID_HOME
  android api:   $ANDROID_API
  build-tools:   $ANDROID_BUILD_TOOLS
  ndk:           $ANDROID_NDK
  java home:     $JAVA_HOME
EOF

  if ! confirm "Proceed with installing packages and SDKs?"; then
    die "Cancelled."
  fi

  install_pacman_packages
  install_flutter
  install_android_sdk
  configure_android_device_access
  write_shell_env
  configure_flutter
  prepare_project

  cat <<EOF

Done.

Restart your shell or run:
  export FLUTTER_HOME="$FLUTTER_HOME"
  export ANDROID_HOME="$ANDROID_HOME"
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  export JAVA_HOME="$JAVA_HOME"
  export NO_PROXY="$LOCAL_NO_PROXY,\${NO_PROXY:-}"
  export no_proxy="\$NO_PROXY"
  export PATH="\$FLUTTER_HOME/bin:\$JAVA_HOME/bin:\$ANDROID_HOME/platform-tools:\$ANDROID_HOME/cmdline-tools/latest/bin:\$PATH"

For USB Android devices, log out and back in if the adbusers group was changed.
EOF
}

main "$@"
