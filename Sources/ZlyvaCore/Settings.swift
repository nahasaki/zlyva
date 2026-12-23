import Foundation

public enum PaletteChoice: String, CaseIterable, Sendable {
    case amber, cold, amberCold
}

public enum RainMode: String, CaseIterable, Sendable {
    case flat, depth, alternating
}

public enum GlyphSize: String, CaseIterable, Sendable {
    case small, medium, large

    /// Columns across a 16:9 display.
    var referenceColumns: Double {
        switch self {
        case .small: 75
        case .medium: 55
        case .large: 40
        }
    }
}

public struct ZlyvaSettings: Equatable, Sendable {
    public static let speedRange = 0.5...1.5
    public static let glowRange = 0.0...1.5

    public var palette = PaletteChoice.amberCold
    public var mode = RainMode.alternating
    public var glyphSize = GlyphSize.medium
    public var speed = 1.0
    public var glow = 1.0

    public init() {}

    /// Reads saved options. A missing or unusable value keeps its default.
    public init(from store: UserDefaults) {
        palette = Self.choice(store, "palette") ?? palette
        mode = Self.choice(store, "mode") ?? mode
        glyphSize = Self.choice(store, "glyphSize") ?? glyphSize
        speed = Self.number(store, "speed", in: Self.speedRange) ?? speed
        glow = Self.number(store, "glow", in: Self.glowRange) ?? glow
    }

    public func save(to store: UserDefaults) {
        store.set(palette.rawValue, forKey: "palette")
        store.set(mode.rawValue, forKey: "mode")
        store.set(glyphSize.rawValue, forKey: "glyphSize")
        store.set(speed, forKey: "speed")
        store.set(glow, forKey: "glow")
    }

    private static func choice<T: RawRepresentable>(_ store: UserDefaults, _ key: String) -> T? where T.RawValue == String {
        (store.object(forKey: key) as? String).flatMap(T.init(rawValue:))
    }

    private static func number(_ store: UserDefaults, _ key: String, in range: ClosedRange<Double>) -> Double? {
        guard let value = store.object(forKey: key) as? Double, value.isFinite else { return nil }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
