import AppKit
import SwiftUI
import ZlyvaCore

/// A window with live controls, or the rain on every display until Esc is pressed.
@MainActor
final class PreviewApp: NSObject, NSApplicationDelegate {
    private let settings: ZlyvaSettings
    private let fullScreen: Bool
    private let startAt: Double
    private var windows: [NSWindow] = []

    private init(settings: ZlyvaSettings, fullScreen: Bool, startAt: Double) {
        self.settings = settings
        self.fullScreen = fullScreen
        self.startAt = startAt
    }

    static func run(settings: ZlyvaSettings, fullScreen: Bool, startAt: Double) {
        let delegate = PreviewApp(settings: settings, fullScreen: fullScreen, startAt: startAt)
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if fullScreen {
            for (index, screen) in NSScreen.screens.enumerated() {
                let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
                window.level = .screenSaver
                show(RainView(frame: NSRect(origin: .zero, size: screen.frame.size), settings: settings, seed: UInt64(index + 1)), in: window)
            }
        } else {
            let frame = NSRect(x: 0, y: 0, width: 1280, height: 720)
            let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "Zlyva Preview"
            window.center()
            let rain = RainView(frame: frame, settings: settings, seed: 1)
            show(rain, in: window)

            let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .utilityWindow], backing: .buffered, defer: false)
            panel.title = "Options"
            panel.contentViewController = NSHostingController(rootView: LiveControls(rain: rain, settings: settings))
            panel.setContentSize(NSSize(width: 380, height: 300))
            panel.setFrameTopLeftPoint(NSPoint(x: window.frame.maxX + 12, y: window.frame.maxY))
            panel.orderFront(nil)
            windows.append(panel)
        }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == 53 else { return event }
            NSApplication.shared.terminate(nil)
            return nil
        }
        NSApplication.shared.activate()
    }

    private func show(_ rain: RainView, in window: NSWindow) {
        window.isReleasedWhenClosed = false
        window.contentView = rain
        window.makeKeyAndOrderFront(nil)
        rain.clockOffset = startAt
        rain.start()
        windows.append(window)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private struct LiveControls: View {
    let rain: RainView
    @State var settings: ZlyvaSettings

    var body: some View {
        SettingsForm(settings: $settings)
            .onChange(of: settings) { rain.settings = settings }
    }
}
