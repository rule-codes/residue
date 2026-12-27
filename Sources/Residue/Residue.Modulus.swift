import CPU

extension Residue {
    public struct Modulus: Hashable, Sendable {
        private let numbers: [UInt64]
        let length: Int
    }
}

extension Residue.Modulus {
    public init(bigEndian bytes: Span<UInt8>) throws(Error) {
        self = try Self(reading: bytes).prepared()
    }

    @inline(never)
    private init(reading bytes: Span<UInt8>) throws(Error) {
        let count = (bytes.count + 7) / 8
        var numbers = [UInt64](repeating: 0, count: 3 * count + 1)
        var span = numbers.mutableSpan
        Self.read(bytes.secret, into: &span)
        guard let low = numbers.first, CPU.Secret.release(low & 1) == 1 else { throw .even }
        var others = low ^ 1
        for word in numbers.dropFirst() { others |= word }
        guard !Residue.Condition(zero: others).released else { throw .one }

        var inverse = low
        for _ in 0..<5 { inverse = inverse &* (2 &- low &* inverse) }
        numbers[3 * count] = 0 &- inverse
        self.init(numbers: numbers, length: bytes.count)
    }

    @inline(never)
    private func prepared() -> Self {
        let modulus = words
        var power = unit
        var room = [UInt64](repeating: 0, count: count)
        var result = [UInt64](repeating: 0, count: numbers.count)
        var value = power.mutableSpan
        var scratch = room.mutableSpan
        var all = result.mutableSpan
        Residue.Words.copy(modulus, to: &all)
        for _ in 0..<64 { for _ in 0..<count { Self.double(&value, modulo: modulus) } }
        Residue.Words.copy(value.span, to: &all, at: count)
        for _ in 0..<count { Self.double(&value, modulo: modulus) }
        for _ in 0..<6 { square(&value, scratch: &scratch) }
        Residue.Words.copy(value.span, to: &all, at: 2 * count)
        all[3 * count] = inverse
        return Self(numbers: result, length: length)
    }

    static func read(_ bytes: Span<UInt8>, into words: inout MutableSpan<UInt64>) {
        var rest = bytes
        for index in words.indices {
            var word: UInt64 = 0
            let part = rest.extracting(last: 8)
            for index in part.indices { word = word << 8 | UInt64(part[index]) }
            words[index] = word
            rest = rest.extracting(droppingLast: 8)
        }
    }

    @inline(__always)
    private static func double(_ value: inout MutableSpan<UInt64>, modulo modulus: Span<UInt64>) {
        var carry: UInt64 = 0
        for index in value.indices {
            (carry, value[index]) = Residue.Words.parts(UInt128(value[index]) &+ UInt128(value[index]) &+ UInt128(carry))
        }
        reduce(&value, top: carry, modulo: modulus)
    }
}

extension Residue.Modulus {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.length == rhs.length else { return false }
        return Residue.Condition(zero: Residue.Words.difference(lhs.words, rhs.words)).released
    }
}

extension Residue.Modulus {
    var count: Int { numbers.count / 3 }

    var unit: [UInt64] {
        let one: [UInt8] = [1]
        var words = [UInt64](repeating: 0, count: count)
        var span = words.mutableSpan
        Self.read(one.span, into: &span)
        return words
    }

    private var words: Span<UInt64> { @inline(__always) get { part(0) } }

    var one: Span<UInt64> { part(1) }

    var square: Span<UInt64> { part(2) }

    private var inverse: UInt64 { numbers.span.secret[3 * count] }

    @inline(__always)
    @_lifetime(borrow self)
    private func part(_ index: Int) -> Span<UInt64> {
        numbers.span.secret.extracting((index * count)..<((index + 1) * count))
    }
}

extension Residue.Modulus {
    func square(_ value: inout MutableSpan<UInt64>, scratch: inout MutableSpan<UInt64>) {
        multiply(value.span, value.span, into: &scratch)
        Residue.Words.copy(scratch.span, to: &value)
    }

    func multiply(_ value: inout MutableSpan<UInt64>, by factor: Span<UInt64>, scratch: inout MutableSpan<UInt64>) {
        multiply(value.span, factor, into: &scratch)
        Residue.Words.copy(scratch.span, to: &value)
    }
}

extension Residue.Modulus {
    func multiply(_ a: Span<UInt64>, _ b: Span<UInt64>, into result: inout MutableSpan<UInt64>) {
        let m = words
        let inverse = inverse
        for index in result.indices { result[index] = 0 }
        let last = m.indices.upperBound &- 1
        var top: UInt64 = 0
        for index in b.indices {
            let word = b[index]
            var (carry, low) = Residue.Words.multiplyAdd(a[0], word, result[0], 0)
            let factor = low &* inverse
            var (reduction, _) = Residue.Words.multiplyAdd(factor, m[0], low, 0)
            for limb in 1..<m.count {
                (carry, low) = Residue.Words.multiplyAdd(a[limb], word, result[limb], carry)
                (reduction, result[limb - 1]) = Residue.Words.multiplyAdd(factor, m[limb], low, reduction)
            }
            (top, result[last]) = Residue.Words.parts(UInt128(top) &+ UInt128(carry) &+ UInt128(reduction))
        }
        Self.reduce(&result, top: top, modulo: m)
    }

    @inline(__always)
    func add(_ other: Span<UInt64>, to value: inout MutableSpan<UInt64>) {
        let carry = Residue.Words.add(other, to: &value)
        Self.reduce(&value, top: carry, modulo: words)
    }

    @inline(__always)
    func subtract(_ other: Span<UInt64>, from value: inout MutableSpan<UInt64>) {
        let borrow = Residue.Words.subtract(other, from: &value)
        _ = Residue.Words.add(words, where: CPU.Secret.mark(0 &- borrow), to: &value)
    }

    private static func reduce(_ value: inout MutableSpan<UInt64>, top: UInt64, modulo modulus: Span<UInt64>) {
        let borrow = Residue.Words.subtract(modulus, from: &value)
        _ = Residue.Words.add(modulus, where: CPU.Secret.mark(0 &- (borrow & (top ^ 1))), to: &value)
    }
}
