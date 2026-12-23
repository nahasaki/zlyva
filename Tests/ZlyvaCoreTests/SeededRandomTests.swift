import Testing
import ZlyvaCore

@Test func sameSeedRepeats() {
    var a = SeededRandom(seed: 7), b = SeededRandom(seed: 7), c = SeededRandom(seed: 8)
    let first = a.next()
    #expect(first == b.next())
    #expect(first != c.next())
}
