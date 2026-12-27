import AppKit
import SwiftUI

// MARK: - CLI Configuration

struct Config {
    var durationSeconds: Int = 30
    var snoozeMinutes: Int = 5
    var soundName: String? = "Glass"
    var title: String = "Rest Your Eyes"
    var subtitle: String = "Look 20 feet away and blink slowly."

    static func parse(arguments: [String]) -> Config {
        var config = Config()
        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            switch arg {
            case "--duration", "-d":
                if i + 1 < arguments.count, let value = Int(arguments[i + 1]), value > 0 {
                    config.durationSeconds = value
                    i += 1
                }
            case "--snooze-minutes", "-s":
                if i + 1 < arguments.count, let value = Int(arguments[i + 1]), value > 0 {
                    config.snoozeMinutes = value
                    i += 1
                }
            case "--sound":
                if i + 1 < arguments.count {
                    let value = arguments[i + 1]
                    config.soundName = (value.lowercased() == "none" || value.isEmpty) ? nil : value
                    i += 1
                }
            case "--no-sound":
                config.soundName = nil
            case "--title":
                if i + 1 < arguments.count {
                    config.title = arguments[i + 1]
                    i += 1
                }
            case "--message":
                if i + 1 < arguments.count {
                    config.subtitle = arguments[i + 1]
                    i += 1
                }
            case "--help", "-h":
                print("""
                Usage: eye-rest-overlay [options]
                  --duration, -d <seconds>       Break duration in seconds (default: 30)
                  --snooze-minutes, -s <minutes> Snooze duration shown on button (default: 5)
                  --sound <name|none>            Completion sound name (default: Glass)
                  --no-sound                     Disable completion sound
                  --title <text>                 Main heading text
                  --message <text>               Subtitle instruction text
                """)
                exit(0)
            default:
                break
            }
            i += 1
        }
        return config
    }
}

// MARK: - Exit Codes

enum OverlayExitCode: Int32 {
    case completed = 0
    case skipped = 2
    case snoozed = 42
}

// MARK: - View Model

@MainActor
final class BreakViewModel: ObservableObject {
    let totalDuration: TimeInterval
    let snoozeMinutes: Int
    let title: String
    let subtitle: String

    @Published var remainingSeconds: Int
    @Published var progress: Double = 0.0
    @Published var escPendingConfirmation: Bool = false
    @Published var breathExpanded: Bool = false

    var onSkip: (() -> Void)?
    var onSnooze: (() -> Void)?

    private var escResetWorkItem: DispatchWorkItem?

    init(config: Config) {
        self.totalDuration = TimeInterval(config.durationSeconds)
        self.snoozeMinutes = config.snoozeMinutes
        self.title = config.title
        self.subtitle = config.subtitle
        self.remainingSeconds = config.durationSeconds
    }

    var formattedTime: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        if mins > 0 {
            return String(format: "%d:%02d", mins, secs)
        }
        return String(format: "0:%02d", secs)
    }

    func update(elapsed: TimeInterval) {
        let clamped = min(max(elapsed, 0), totalDuration)
        progress = totalDuration > 0 ? clamped / totalDuration : 1.0
        let remaining = max(0, Int(ceil(totalDuration - clamped)))
        if remaining != remainingSeconds {
            remainingSeconds = remaining
        }
    }

    func handleEscapeKey() {
        if escPendingConfirmation {
            escResetWorkItem?.cancel()
            escPendingConfirmation = false
            onSkip?()
        } else {
            escPendingConfirmation = true
            escResetWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                self?.escPendingConfirmation = false
            }
            escResetWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: workItem)
        }
    }
}

// MARK: - Visual Effect Blur Backdrop

struct VisualEffectBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .fullScreenUI
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - SwiftUI Overlay View

struct BreakOverlayView: View {
    @ObservedObject var viewModel: BreakViewModel

    var body: some View {
        ZStack {
            VisualEffectBackdrop()

            // Deep, low-glare dark tint to keep the screen gentle on tired eyes
            RadialGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.08, green: 0.11, blue: 0.15).opacity(0.86),
                    Color(red: 0.03, green: 0.05, blue: 0.08).opacity(0.95)
                ]),
                center: .center,
                startRadius: 60,
                endRadius: 900
            )

            VStack(spacing: 32) {
                Spacer()

                // Countdown Ring + Timer
                ZStack {
                    // Subtle breathing aura
                    Circle()
                        .fill(Color(red: 0.45, green: 0.72, blue: 0.85).opacity(viewModel.breathExpanded ? 0.10 : 0.04))
                        .frame(width: viewModel.breathExpanded ? 276 : 244, height: viewModel.breathExpanded ? 276 : 244)
                        .animation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: viewModel.breathExpanded)

                    // Track ring
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 6)
                        .frame(width: 220, height: 220)

                    // Progress ring
                    Circle()
                        .trim(from: 0, to: CGFloat(1.0 - viewModel.progress))
                        .stroke(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.48, green: 0.78, blue: 0.88),
                                    Color(red: 0.62, green: 0.85, blue: 0.78)
                                ]),
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .frame(width: 220, height: 220)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.1), value: viewModel.progress)

                    VStack(spacing: 6) {
                        Image(systemName: "eye")
                            .font(.system(size: 22, weight: .light))
                            .foregroundColor(Color.white.opacity(0.55))

                        Text(viewModel.formattedTime)
                            .font(.system(size: 54, weight: .ultraLight, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(Color.white.opacity(0.92))
                    }
                }

                // Title & Guidance
                VStack(spacing: 10) {
                    Text(viewModel.title)
                        .font(.system(size: 32, weight: .light, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.92))

                    Text(viewModel.subtitle)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(Color.white.opacity(0.60))
                        .multilineTextAlignment(.center)
                }

                Spacer()

                // Subtle bottom controls
                VStack(spacing: 14) {
                    HStack(spacing: 16) {
                        Button(action: { viewModel.onSnooze?() }) {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 13))
                                Text("Snooze \(viewModel.snoozeMinutes) min")
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .foregroundColor(Color.white.opacity(0.75))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(Color.white.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
                            )
                            .cornerRadius(20)
                        }
                        .buttonStyle(.plain)

                        Button(action: { viewModel.onSkip?() }) {
                            Text("Skip")
                                .font(.system(size: 14, weight: .regular))
                                .foregroundColor(Color.white.opacity(0.50))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(Color.white.opacity(0.04))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                                .cornerRadius(20)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(viewModel.escPendingConfirmation ? "Press Esc again to skip" : "Press Esc twice to skip")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(
                            viewModel.escPendingConfirmation
                                ? Color(red: 0.95, green: 0.78, blue: 0.45).opacity(0.90)
                                : Color.white.opacity(0.32)
                        )
                        .animation(.easeInOut(duration: 0.2), value: viewModel.escPendingConfirmation)
                }
                .padding(.bottom, 48)
            }
            .padding(.horizontal, 40)
        }
        .ignoresSafeArea()
        .onAppear {
            viewModel.breathExpanded = true
        }
    }
}

// MARK: - Borderless Key-Capable Window

final class OverlayWindow: NSWindow {
    var onEscapePressed: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape key
            onEscapePressed?()
        } else {
            super.keyDown(with: event)
        }
    }
}

// MARK: - Application Delegate & Overlay Controller

@MainActor
final class OverlayAppDelegate: NSObject, NSApplicationDelegate {
    private let config: Config
    private let viewModel: BreakViewModel
    private var windows: [OverlayWindow] = []
    private var timer: Timer?
    private var startDate: Date?
    private var isDismissing = false

    init(config: Config) {
        self.config = config
        self.viewModel = BreakViewModel(config: config)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        viewModel.onSkip = { [weak self] in
            self?.dismiss(exitCode: .skipped, playCompletionSound: false)
        }
        viewModel.onSnooze = { [weak self] in
            self?.dismiss(exitCode: .snoozed, playCompletionSound: false)
        }

        buildWindows()
        startCountdown()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screensChanged() {
        guard !isDismissing else { return }
        for window in windows {
            window.orderOut(nil)
        }
        windows.removeAll()
        buildWindows(animateFadeIn: false)
    }

    private func buildWindows(animateFadeIn: Bool = true) {
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            exit(0)
        }

        for screen in screens {
            let window = OverlayWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.setFrame(screen.frame, display: true)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = false
            window.isReleasedWhenClosed = false
            window.onEscapePressed = { [weak self] in
                self?.viewModel.handleEscapeKey()
            }

            let hostingView = NSHostingView(rootView: BreakOverlayView(viewModel: viewModel))
            hostingView.frame = NSRect(origin: .zero, size: screen.frame.size)
            hostingView.autoresizingMask = [.width, .height]
            window.contentView = hostingView

            if animateFadeIn {
                window.alphaValue = 0.0
            }

            windows.append(window)
        }

        NSApp.activate(ignoringOtherApps: true)
        for (index, window) in windows.enumerated() {
            if index == 0 {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.orderFrontRegardless()
            }
        }

        if animateFadeIn {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.35
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                for window in windows {
                    window.animator().alphaValue = 1.0
                }
            }
        }
    }

    private func startCountdown() {
        startDate = Date()
        let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard let startDate, !isDismissing else { return }
        let elapsed = Date().timeIntervalSince(startDate)
        viewModel.update(elapsed: elapsed)

        if elapsed >= viewModel.totalDuration {
            dismiss(exitCode: .completed, playCompletionSound: true)
        }
    }

    private func dismiss(exitCode: OverlayExitCode, playCompletionSound: Bool) {
        guard !isDismissing else { return }
        isDismissing = true
        timer?.invalidate()
        timer = nil

        if playCompletionSound, let soundName = config.soundName,
           let sound = NSSound(named: NSSound.Name(soundName)) {
            sound.play()
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            for window in windows {
                window.animator().alphaValue = 0.0
            }
        }, completionHandler: {
            // Brief pause if a completion chime is playing so it doesn't get cut off abruptly
            let delay: TimeInterval = playCompletionSound ? 0.6 : 0.0
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                exit(exitCode.rawValue)
            }
        })
    }
}

// MARK: - Entry Point

let config = Config.parse(arguments: CommandLine.arguments)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let delegate = MainActor.assumeIsolated {
    OverlayAppDelegate(config: config)
}
app.delegate = delegate

// Handle SIGTERM / SIGINT cleanly
signal(SIGINT, SIG_IGN)
signal(SIGTERM, SIG_IGN)
let sigintSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
sigintSource.setEventHandler { exit(0) }
sigintSource.resume()
let sigtermSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
sigtermSource.setEventHandler { exit(0) }
sigtermSource.resume()

app.run()
