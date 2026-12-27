# Eye Rest

A lightweight native macOS break reminder that blocks all screens every 30 minutes for a 30-second eye rest.

## Features

- **Full-screen overlay across all displays** — covers the menu bar, Dock, and full-screen apps with a calm, low-glare dark blur and animated countdown ring.
- **Gentle completion chime** — plays a subtle sound when the 30 seconds are up so you can look away from the screen until it's over.
- **Safe dismissal** — click **Skip** or press `Esc` twice within 2.5 seconds to dismiss (prevents accidental dismissal while staying meeting-friendly).
- **Snooze 5 min** — defer a break for 5 minutes right from the overlay.

## Install

Requires Xcode Command Line Tools (`swiftc`).

```sh
./install.sh
```

## Test The Overlay

Run a full 30-second break immediately:

```sh
./scripts/eye-rest.sh
```

Or test with a shorter countdown (e.g., 5 seconds):

```sh
./scripts/eye-rest.sh --duration 5
```

## Stop Reminders

```sh
./uninstall.sh
```

## How It Works

- `src/EyeRestOverlay.swift` is a zero-dependency native Swift (AppKit + SwiftUI) full-screen overlay binary.
- `scripts/eye-rest.sh` launches the overlay, prevents overlapping instances, and handles 5-minute snoozes.
- `install.sh` compiles the overlay to `~/Library/Application Support/EyeRest/eye-rest-overlay`, copies `eye-rest.sh`, and installs a user LaunchAgent at `~/Library/LaunchAgents/com.mishal.eyerest.plist`.
- The LaunchAgent runs every `1800` seconds (30 minutes).
