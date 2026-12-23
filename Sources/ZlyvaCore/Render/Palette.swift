/// Phosphor colours in linear RGB.
public struct Palette: Equatable, Sendable {
    public let head: SIMD3<Float>
    public let tail: SIMD3<Float>

    public init(_ choice: PaletteChoice) {
        switch choice {
        case .amber:
            head = [1, 0.82, 0.45]
            tail = [1, 0.50, 0.08]
        case .cold:
            head = [0.90, 0.96, 1]
            tail = [0.45, 0.70, 1]
        case .amberCold:
            head = [0.82, 0.92, 1]
            tail = [1, 0.50, 0.08]
        }
    }
}
