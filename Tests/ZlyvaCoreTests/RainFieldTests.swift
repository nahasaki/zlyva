import Testing
import ZlyvaCore

struct RainFieldTests {
    private let step = 1.0 / 60

    private func field(seed: UInt64 = 1) -> RainField {
        RainField(streams: 55, rows: 25, glyphCount: 64, seed: seed)
    }

    private func key(_ cell: RainCell) -> Int { cell.stream * 1000 + cell.row }

    @Test func sameSeedSameRain() {
        var a = field(), b = field(), other = field(seed: 2)
        for _ in 0..<600 {
            a.advance(by: step, speed: 1)
            b.advance(by: step, speed: 1)
            other.advance(by: step, speed: 1)
        }
        #expect(a.cells == b.cells)
        #expect(a.cells != other.cells)
    }

    @Test func firstFrameIsNotEmpty() {
        #expect(field().cells.count > 55)
    }

    @Test func cellsStayInRange() {
        var rain = field()
        for _ in 0..<1200 {
            rain.advance(by: step, speed: 1)
            let inRange = rain.cells.allSatisfy {
                (0..<55).contains($0.stream) && (0..<25).contains($0.row) && (0..<64).contains($0.glyph)
                    && $0.brightness > 0 && $0.brightness <= 1
            }
            #expect(inRange)
        }
    }

    @Test func litGlyphsStayInPlaceAndFade() {
        var rain = field()
        var before = Dictionary(uniqueKeysWithValues: rain.cells.map { (key($0), $0) })
        var glyphChanges = 0, compared = 0
        for _ in 0..<1200 {
            rain.advance(by: step, speed: 1)
            let now = Dictionary(uniqueKeysWithValues: rain.cells.map { (key($0), $0) })
            for (key, cell) in now {
                guard let old = before[key], !cell.isHead else { continue }
                compared += 1
                #expect(cell.brightness <= old.brightness)
                if cell.glyph != old.glyph { glyphChanges += 1 }
            }
            before = now
        }
        #expect(glyphChanges > 0)
        #expect(Double(glyphChanges) / Double(compared) < 0.01)
    }

    @Test func headIsBrightest() {
        var rain = field()
        for _ in 0..<300 { rain.advance(by: step, speed: 1) }
        for cells in Dictionary(grouping: rain.cells, by: \.stream).values {
            // Glyphs that are still lighting up sit below the full head.
            let upwards = cells.filter { !$0.isHead || $0.brightness == 1 }.sorted { $0.row > $1.row }
            guard !upwards.isEmpty else { continue }
            for (lower, upper) in zip(upwards, upwards.dropFirst()) {
                #expect(lower.brightness > upper.brightness)
            }
            let headsAbove = upwards.dropFirst().filter(\.isHead).count
            #expect(headsAbove == 0)
            if upwards[0].isHead { #expect(upwards[0].brightness == 1) }
        }
        let heads = rain.cells.filter(\.isHead).count
        #expect(heads > 0)
    }

    @Test func headLightsUpSmoothly() {
        var rain = field()
        var before = Dictionary(uniqueKeysWithValues: rain.cells.map { (key($0), $0) })
        var rising: [Int: Int] = [:]
        var frames: [Int] = []
        var biggestStep: Float = 0
        var glyphChanges = 0
        for _ in 0..<1200 {
            rain.advance(by: step, speed: 1)
            let now = Dictionary(uniqueKeysWithValues: rain.cells.map { (key($0), $0) })
            for (key, cell) in now where cell.isHead {
                let old = before[key]
                biggestStep = max(biggestStep, cell.brightness - (old?.brightness ?? 0))
                if old == nil { rising[key] = 0 }
                guard let count = rising[key] else { continue }
                if let old, cell.brightness < 1, old.glyph != cell.glyph { glyphChanges += 1 }
                rising[key] = count + 1
                if cell.brightness == 1 {
                    frames.append(count + 1)
                    rising[key] = nil
                }
            }
            before = now
        }
        #expect(biggestStep < 0.25, "biggest step \(biggestStep)")
        #expect(glyphChanges == 0)
        #expect(frames.count > 1000)
        // Soft, but still quick: between 0.1 and 0.25 seconds.
        let quick = frames.allSatisfy { (6...15).contains($0) }
        #expect(quick, "frames \(frames.min() ?? 0)...\(frames.max() ?? 0)")
    }

    @Test func mostlyBlack() {
        var rain = field()
        var lit = 0
        for _ in 0..<3600 {
            rain.advance(by: step, speed: 1)
            lit += rain.cells.count
        }
        let share = Double(lit) / Double(3600 * 55 * 25)
        #expect((0.15...0.45).contains(share), "lit share \(share)")
    }

    @Test func hugeStepIsClamped() {
        var woken = field(), normal = field()
        woken.advance(by: 3600, speed: 1)
        normal.advance(by: 0.1, speed: 1)
        #expect(woken.cells == normal.cells)
    }

    @Test(arguments: [0.0, -1.0, .nan])
    func unusableStepChangesNothing(seconds: Double) {
        var rain = field()
        let before = rain.cells
        rain.advance(by: seconds, speed: 1)
        #expect(rain.cells == before)
    }

    @Test func fasterSpeedMovesFurther() {
        var fast = field(), normal = field()
        for _ in 0..<60 { fast.advance(by: step, speed: 1.5) }
        for _ in 0..<90 { normal.advance(by: step, speed: 1) }
        #expect(abs(fast.cells.count - normal.cells.count) <= 1)
        let light = { (rain: RainField) in rain.cells.reduce(0) { $0 + $1.brightness } }
        #expect(abs(light(fast) - light(normal)) < 0.05)
    }

    @Test func noStrobe() {
        var rain = field()
        var before = rain.cells.reduce(0) { $0 + $1.brightness }
        for _ in 0..<3600 {
            rain.advance(by: step, speed: 1)
            let now = rain.cells.reduce(0) { $0 + $1.brightness }
            #expect(abs(now - before) / before < 0.05)
            before = now
        }
    }
}
