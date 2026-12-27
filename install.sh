#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
SOURCE_SCRIPT_PATH="$ROOT_DIR/scripts/eye-rest.sh"
SOURCE_SWIFT_PATH="$ROOT_DIR/src/EyeRestOverlay.swift"
APP_SUPPORT_DIR="$HOME/Library/Application Support/EyeRest"
SCRIPT_PATH="$APP_SUPPORT_DIR/eye-rest.sh"
OVERLAY_BIN_PATH="$APP_SUPPORT_DIR/eye-rest-overlay"
TEMPLATE_PATH="$ROOT_DIR/launchagents/com.mishal.eyerest.plist"
AGENT_DIR="$HOME/Library/LaunchAgents"
AGENT_PATH="$AGENT_DIR/com.mishal.eyerest.plist"
LABEL="com.mishal.eyerest"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc is required to build the full-screen overlay." >&2
  echo "Install Xcode Command Line Tools with: xcode-select --install" >&2
  exit 1
fi

chmod +x "$SOURCE_SCRIPT_PATH"
mkdir -p "$APP_SUPPORT_DIR"

echo "Building Eye Rest full-screen overlay..."
/usr/bin/swiftc -O -framework AppKit -framework SwiftUI "$SOURCE_SWIFT_PATH" -o "$OVERLAY_BIN_PATH"
chmod +x "$OVERLAY_BIN_PATH"

cp "$SOURCE_SCRIPT_PATH" "$SCRIPT_PATH"
chmod +x "$SCRIPT_PATH"

mkdir -p "$AGENT_DIR"
sed "s#__SCRIPT_PATH__#$SCRIPT_PATH#g" "$TEMPLATE_PATH" > "$AGENT_PATH"

if launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1; then
  launchctl bootout "gui/$(id -u)" "$AGENT_PATH" >/dev/null 2>&1 || true
fi

launchctl bootstrap "gui/$(id -u)" "$AGENT_PATH"
launchctl enable "gui/$(id -u)/$LABEL"
launchctl kickstart -k "gui/$(id -u)/$LABEL"

echo "Eye Rest is installed. You will get a 30-second full-screen rest break every 30 minutes."
echo "To stop it, run: $ROOT_DIR/uninstall.sh"
