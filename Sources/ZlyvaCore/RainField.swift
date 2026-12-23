import Foundation

public struct RainCell: Equatable, Sendable {
    public var stream: Int
    /// Row 0 is the top.
    public var row: Int
    public var glyph: Int
    public var brightness: Float
    /// True for the full head and for a glyph lighting up to become the next one.
    public var isHead: Bool
}

/// Streams of glyphs falling down a fixed grid.
///
/// Glyphs never move. A bright head passes over the rows: each row lights up just
/// before the head arrives, and then fades like phosphor. Everything follows from the seed and the elapsed time.
public struct RainField: Sendable {
    enum Tuning {
        static let rowsPerSecond = 4.0...9.0
        static let tailRows = 10.0...22.0
        static let pause = 0.5...5.0
        /// Seconds for a glyph to light up, ending as the head arrives.
        static let rise = 0.16
        /// Seconds for a glyph to fade to about a third.
        static let decay = 1.1
        static let changeInterval = 0.25
        static let changeChance = 0.04
        static let longestStep = 0.1
    }

    private struct Stream: Sendable {
        var random: SeededRandom
        var start = 0.0
        var end = 0.0
        var rowsPerSecond = 1.0
        var tail = 1.0
        /// Unique for each pass down the screen, so glyphs differ every time.
        var pass: UInt64 = 0

        mutating func begin(at time: Double, rows: Int) {
            rowsPerSecond = .random(in: Tuning.rowsPerSecond, using: &random)
            tail = .random(in: Tuning.tailRows, using: &random)
            pass = random.next()
            start = time + Tuning.rise
            let fall = (Double(rows) + tail + 1) / rowsPerSecond
            end = start + fall + .random(in: Tuning.pause, using: &random)
        }
    }

    private let rows: Int
    private let glyphCount: Int
    private var time = 0.0
    private var streams: [Stream]

    public init(streams count: Int, rows: Int, glyphCount: Int, seed: UInt64) {
        self.rows = rows
        self.glyphCount = glyphCount
        var random = SeededRandom(seed: seed)
        streams = (0..<count).map { _ in
            var stream = Stream(random: SeededRandom(seed: random.next()))
            stream.begin(at: 0, rows: rows)
            // Start partway through, so the first frame already has rain.
            let shift = Double.random(in: 0..<stream.end, using: &stream.random)
            stream.start -= shift
            stream.end -= shift
            return stream
        }
    }

    /// Long gaps, such as waking from sleep, count as one short step.
    public mutating func advance(by seconds: Double, speed: Double) {
        guard seconds > 0 else { return }
        time += min(seconds, Tuning.longestStep) * speed
        for index in streams.indices {
            while time >= streams[index].end {
                streams[index].begin(at: streams[index].end, rows: rows)
            }
        }
    }

    public var cells: [RainCell] {
        var result: [RainCell] = []
        result.reserveCapacity(streams.count * 12)
        for (index, stream) in streams.enumerated() {
            let head = (time - stream.start) * stream.rowsPerSecond
            let headRow = Int(head.rounded(.down))
            let top = max(0, Int((head - 1 - stream.tail).rounded(.up)))
            let bottom = min(Int((head + Tuning.rise * stream.rowsPerSecond).rounded(.down)), rows - 1)
            guard top <= bottom else { continue }
            for row in top...bottom {
                let isHead = row >= headRow
                let brightness = isHead
                    ? Self.rise(rowsAhead: Double(row) - head, stream)
                    : Self.fade(rowsBehind: head - Double(row) - 1, stream)
                guard brightness > 0 else { continue }
                result.append(RainCell(
                    stream: index, row: row, glyph: glyph(row, stream), brightness: brightness, isHead: isHead
                ))
            }
        }
        return result
    }

    private static func rise(rowsAhead: Double, _ stream: Stream) -> Float {
        guard rowsAhead > 0 else { return 1 }
        let progress = smoothstep(0, 1, Float(1 - rowsAhead / stream.rowsPerSecond / Tuning.rise))
        // The eye sees dim light as brighter than it is, so an even rise needs the square.
        return progress * progress
    }

    private static func fade(rowsBehind: Double, _ stream: Stream) -> Float {
        let age = rowsBehind / stream.rowsPerSecond
        let progress = rowsBehind / stream.tail
        // The second factor brings the end of the tail to exactly zero.
        return Float(exp(-age / Tuning.decay) * (1 - progress * progress * progress))
    }

    /// Finds the last moment this glyph changed and derives its shape from it.
    private func glyph(_ row: Int, _ stream: Stream) -> Int {
        let cell = SeededRandom.mix(stream.pass &+ UInt64(row))
        let lit = stream.start + Double(row) / stream.rowsPerSecond
        let first = Int((lit / Tuning.changeInterval).rounded(.down))
        // A glyph that is still lighting up already has its first shape.
        var moment = max(first, Int((time / Tuning.changeInterval).rounded(.down)))
        while moment > first {
            let roll = SeededRandom.mix(cell ^ UInt64(bitPattern: Int64(moment)))
            if Double(roll >> 11) * 0x1p-53 < Tuning.changeChance { break }
            moment -= 1
        }
        let shape = SeededRandom.mix(cell &+ SeededRandom.mix(UInt64(bitPattern: Int64(moment))))
        return Int(shape % UInt64(glyphCount))
    }
}
