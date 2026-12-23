import AppKit
import Testing
import ZlyvaCore
@testable import ZlyvaSaver

@MainActor
struct SaverViewTests {
    @Test func startsAndStops() throws {
        let view = try #require(ZlyvaSaverView(frame: NSRect(x: 0, y: 0, width: 320, height: 200), isPreview: true))
        #expect(!view.isRaining)
        view.startAnimation()
        #expect(view.isRaining)
        view.stopAnimation()
        #expect(!view.isRaining)
    }

    @Test func offersOptions() throws {
        let view = try #require(ZlyvaSaverView(frame: NSRect(x: 0, y: 0, width: 320, height: 200), isPreview: true))
        #expect(view.hasConfigureSheet)
        let sheet = try #require(view.configureSheet)
        let content = try #require(sheet.contentView)
        #expect(content.frame.width >= 400)
        #expect(content.frame.height >= 300)
    }

    @Test func optionsSaveOnlyWhenAccepted() throws {
        let name = "local.zlyva.tests.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }

        var closed = 0
        let cancelled = OptionsModel(store: store) { closed += 1 }
        cancelled.settings.palette = .cold
        cancelled.cancel()
        #expect(ZlyvaSettings(from: store) == ZlyvaSettings())

        let accepted = OptionsModel(store: store) { closed += 1 }
        accepted.settings.palette = .cold
        accepted.accept()
        #expect(ZlyvaSettings(from: store).palette == .cold)

        let reset = OptionsModel(store: store) { closed += 1 }
        #expect(reset.settings.palette == .cold)
        reset.reset()
        #expect(reset.settings == ZlyvaSettings())
        #expect(ZlyvaSettings(from: store).palette == .cold)
        #expect(closed == 2)
    }
}
