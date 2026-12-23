import Foundation
import Testing
import ZlyvaCore

struct SettingsTests {
    private func withStore(_ body: (UserDefaults) throws -> Void) rethrows {
        let name = "local.zlyva.tests.\(UUID().uuidString)"
        let store = UserDefaults(suiteName: name)!
        defer { store.removePersistentDomain(forName: name) }
        try body(store)
    }

    @Test func roundTrip() {
        withStore { store in
            var settings = ZlyvaSettings()
            settings.palette = .cold
            settings.mode = .depth
            settings.glyphSize = .large
            settings.speed = 1.25
            settings.glow = 0.5
            settings.save(to: store)
            #expect(ZlyvaSettings(from: store) == settings)
        }
    }

    @Test func emptyStoreGivesDefaults() {
        withStore { #expect(ZlyvaSettings(from: $0) == ZlyvaSettings()) }
    }

    @Test func badValuesFallBack() {
        withStore { store in
            store.set("green", forKey: "palette")
            store.set(5, forKey: "mode")
            store.set(["x"], forKey: "glyphSize")
            store.set("fast", forKey: "speed")
            store.set(Double.nan, forKey: "glow")
            #expect(ZlyvaSettings(from: store) == ZlyvaSettings())
        }
    }

    @Test func outOfRangeClamps() {
        withStore { store in
            store.set(99.0, forKey: "speed")
            store.set(-1.0, forKey: "glow")
            let settings = ZlyvaSettings(from: store)
            #expect(settings.speed == 1.5)
            #expect(settings.glow == 0)
        }
    }
}
