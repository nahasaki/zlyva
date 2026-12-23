import AppKit
import SwiftUI
import ZlyvaCore

/// Holds edits until they are accepted.
@MainActor
@Observable
final class OptionsModel {
    var settings: ZlyvaSettings

    @ObservationIgnored private let store: UserDefaults
    @ObservationIgnored private let close: () -> Void

    init(store: UserDefaults, close: @escaping () -> Void) {
        self.store = store
        self.close = close
        settings = ZlyvaSettings(from: store)
    }

    func accept() {
        settings.save(to: store)
        store.synchronize()
        close()
    }

    func cancel() { close() }

    func reset() { settings = ZlyvaSettings() }
}

struct OptionsSheet: View {
    private static let size = CGSize(width: 420, height: 380)

    @Bindable var model: OptionsModel

    var body: some View {
        VStack(spacing: 0) {
            SettingsForm(settings: $model.settings)
            HStack {
                Button("Reset", action: model.reset)
                Spacer()
                Button("Cancel", role: .cancel, action: model.cancel).keyboardShortcut(.cancelAction)
                Button("OK", action: model.accept).keyboardShortcut(.defaultAction)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    static func window(store: UserDefaults) -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = "Zlyva"
        let model = OptionsModel(store: store) { [weak window] in
            guard let window else { return }
            if let parent = window.sheetParent { parent.endSheet(window) } else { window.close() }
        }
        window.contentViewController = NSHostingController(rootView: OptionsSheet(model: model))
        // The hosting view has no size until its first layout, which may come after the sheet opens.
        window.setContentSize(size)
        return window
    }
}
