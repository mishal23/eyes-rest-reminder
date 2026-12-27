#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DURATION_SECONDS="${EYE_REST_DURATION:-30}"
SNOOZE_MINUTES="${EYE_REST_SNOOZE_MINUTES:-5}"
LOCK_DIR="/tmp/com.mishal.eyerest.lock"

# Parse optional overrides (e.g. --duration 5 --snooze-minutes 1)
EXTRA_ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --duration|-d)
      DURATION_SECONDS="$2"
      shift 2
      ;;
    --snooze-minutes|-s)
      SNOOZE_MINUTES="$2"
      shift 2
      ;;
    *)
      EXTRA_ARGS+=("$1")
      shift
      ;;
  esac
done

# Resolve or build the overlay binary
if [[ -x "$SCRIPT_DIR/eye-rest-overlay" ]]; then
  OVERLAY_BIN="$SCRIPT_DIR/eye-rest-overlay"
else
  REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
  SOURCE_FILE="$REPO_ROOT/src/EyeRestOverlay.swift"
  BUILD_DIR="$REPO_ROOT/build"
  OVERLAY_BIN="$BUILD_DIR/eye-rest-overlay"

  if [[ ! -f "$SOURCE_FILE" ]]; then
    echo "Error: Could not find EyeRestOverlay.swift or compiled eye-rest-overlay binary." >&2
    exit 1
  fi

  if [[ ! -x "$OVERLAY_BIN" || "$SOURCE_FILE" -nt "$OVERLAY_BIN" ]]; then
    mkdir -p "$BUILD_DIR"
    /usr/bin/swiftc -O -framework AppKit -framework SwiftUI "$SOURCE_FILE" -o "$OVERLAY_BIN"
  fi
fi

# Prevent overlapping overlay instances
acquire_lock() {
  if mkdir "$LOCK_DIR" 2>/dev/null; then
    echo "$$" > "$LOCK_DIR/pid"
    return 0
  fi

  if [[ -f "$LOCK_DIR/pid" ]]; then
    local existing_pid
    existing_pid="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
    if [[ -n "$existing_pid" ]] && kill -0 "$existing_pid" 2>/dev/null; then
      return 1
    fi
  fi

  rm -rf "$LOCK_DIR"
  mkdir "$LOCK_DIR"
  echo "$$" > "$LOCK_DIR/pid"
  return 0
}

if ! acquire_lock; then
  exit 0
fi

cleanup() {
  rm -rf "$LOCK_DIR"
}
trap cleanup EXIT INT TERM

# Run the overlay; exit code 42 means the user clicked Snooze
while true; do
  set +e
  "$OVERLAY_BIN" \
    --duration "$DURATION_SECONDS" \
    --snooze-minutes "$SNOOZE_MINUTES" \
    "${EXTRA_ARGS[@]}"
  EXIT_CODE=$?
  set -e

  if [[ "$EXIT_CODE" -eq 42 ]]; then
    echo "Eye Rest snoozed for $SNOOZE_MINUTES minute(s)."
    sleep $((SNOOZE_MINUTES * 60))
    continue
  fi

  break
done
