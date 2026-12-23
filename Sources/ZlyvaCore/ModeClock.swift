import QuartzCore

/// Decides how far the view is between flat (0) and depth (1).
public enum ModeClock {
    private static let hold = 240.0
    private static let transition = 8.0

    public static func blend(mode: RainMode, elapsed: Double) -> Float {
        switch mode {
        case .flat: return 0
        case .depth: return 1
        case .alternating:
            let half = hold + transition
            let moment = elapsed.truncatingRemainder(dividingBy: 2 * half)
            let entering = smoothstep(Float(hold), Float(half), Float(moment))
            let leaving = smoothstep(Float(half + hold), Float(2 * half), Float(moment))
            return entering - leaving
        }
    }
}

/// One clock for every view in the process, so all displays change mode together.
@MainActor
public final class SharedClock {
    public static let shared = SharedClock()

    private let now: () -> Double
    private var start = 0.0
    private var views = 0

    init(now: @escaping () -> Double = CACurrentMediaTime) {
        self.now = now
    }

    public func join() {
        if views == 0 { start = now() }
        views += 1
    }

    public func leave() {
        views = max(0, views - 1)
    }

    public var elapsed: Double { views == 0 ? 0 : now() - start }
}

func smoothstep(_ low: Float, _ high: Float, _ value: Float) -> Float {
    let x = min(max((value - low) / (high - low), 0), 1)
    return x * x * (3 - 2 * x)
}
