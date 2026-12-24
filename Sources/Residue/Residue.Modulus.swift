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
        CPU.Secret.mark(bytes.bytes)
        let count = (bytes.count + 7) / 8
        var words = [UInt64](repeating: 0, count: count)
        var span = words.mutableSpan
        Self.read(bytes, into: &span)
        guard let low = words.first, CPU.Secret.release(low & 1) == 1 else { throw .even }
        var others = low ^ 1
        for index in words.indices.dropFirst() { others |= words[index] }
        guard !Residue.Condition(zero: others).released else { throw .one }

        var inverse = low
        for _ in 0..<5 { inverse = inverse &* (2 &- low &* inverse) }

        var numbers = [UInt64](repeating: 0, count: 3 * count + 1)
        var all = numbers.mutableSpan
        for index in 0..<count { all[index] = words[index] }
        all[3 * count] = 0 &- inverse
        self.init(numbers: numbers, length: bytes.count)
    }

    @inline(never)
    private func prepared() -> Self {
        mark()
        let count = count
        var power = [UInt64](repeating: 0, count: count)
        var room = [UInt64](repeating: 0, count: count)
        var value = power.mutableSpan
        var scratch = room.mutableSpan
        value[0] = 1
        for _ in 0..<(64 * count) { double(&value, scratch: &scratch) }
        var result = [UInt64](repeating: 0, count: 3 * count + 1)
        var rest = result.mutableSpan
        for index in 0..<count {
            rest[index] = words[index]
            rest[count + index] = value[index]
        }
        for _ in 0..<count { double(&value, scratch: &scratch) }
        for _ in 0..<6 { square(&value, scratch: &scratch) }
        for index in 0..<count { rest[2 * count + index] = value[index] }
        rest[3 * count] = inverse
        return Self(numbers: result, length: length)
    }

    static func read(_ bytes: Span<UInt8>, into words: inout MutableSpan<UInt64>) {
        for index in words.indices { words[index] = 0 }
        for index in bytes.indices {
            words[index / 8] |= UInt64(bytes[bytes.count - (index + 1)]) << UInt64(index % 8 * 8)
        }
    }

    private func double(_ value: inout MutableSpan<UInt64>, scratch: inout MutableSpan<UInt64>) {
        add(value.span, value.span, into: &scratch)
        for index in value.indices { value[index] = scratch[index] }
    }
}

extension Residue.Modulus {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.length == rhs.length else { return false }
        lhs.mark()
        rhs.mark()
        var difference: UInt64 = 0
        for index in lhs.words.indices { difference |= lhs.words[index] ^ rhs.words[index] }
        return Residue.Condition(zero: difference).released
    }

    @inline(__always)
    func mark() { CPU.Secret.mark(numbers.span.bytes) }
}

extension Residue.Modulus {
    var count: Int { (length + 7) / 8 }

    private var words: Span<UInt64> { numbers.span.extracting(first: count) }

    var one: Span<UInt64> { numbers.span.extracting(count..<(2 * count)) }

    var square: Span<UInt64> { numbers.span.extracting((2 * count)..<(3 * count)) }

    private var inverse: UInt64 { numbers[3 * count] }
}

extension Residue.Modulus {
    func square(_ value: inout MutableSpan<UInt64>, scratch: inout MutableSpan<UInt64>) {
        multiply(value.span, value.span, into: &scratch)
        for index in value.indices { value[index] = scratch[index] }
    }

    func multiply(_ value: inout MutableSpan<UInt64>, by factor: Span<UInt64>, scratch: inout MutableSpan<UInt64>) {
        multiply(value.span, factor, into: &scratch)
        for index in value.indices { value[index] = scratch[index] }
    }
}

extension Residue.Modulus {
    func multiply(_ a: Span<UInt64>, _ b: Span<UInt64>, into result: inout MutableSpan<UInt64>) {
        let m = words
        let inverse = inverse
        for index in result.indices { result[index] = 0 }
        let last = m.indices.upperBound - 1
        var top: UInt64 = 0
        for index in b.indices {
            let word = b[index]
            var (carry, low) = Self.multiplyAdd(a[0], word, result[0], 0)
            let factor = low &* inverse
            var (reduction, _) = Self.multiplyAdd(factor, m[0], low, 0)
            for limb in 1..<m.count {
                (carry, low) = Self.multiplyAdd(a[limb], word, result[limb], carry)
                (reduction, result[limb - 1]) = Self.multiplyAdd(factor, m[limb], low, reduction)
            }
            (top, result[last]) = Self.add(top, carry, reduction)
        }
        reduce(&result, top: top)
    }

    @inline(__always)
    func add(_ a: Span<UInt64>, _ b: Span<UInt64>, into value: inout MutableSpan<UInt64>) {
        var carry: UInt64 = 0
        for index in value.indices { (carry, value[index]) = Self.add(a[index], b[index], carry) }
        reduce(&value, top: carry)
    }

    @inline(__always)
    func subtract(_ a: Span<UInt64>, _ b: Span<UInt64>, into value: inout MutableSpan<UInt64>) {
        let m = words
        var borrow: UInt64 = 0
        for index in value.indices { (borrow, value[index]) = Self.subtract(a[index], b[index], borrow) }
        let mask = CPU.Secret.mark(0 &- borrow)
        var carry: UInt64 = 0
        for index in value.indices { (carry, value[index]) = Self.add(value[index], m[index] & mask, carry) }
    }

    private func reduce(_ value: inout MutableSpan<UInt64>, top: UInt64) {
        let m = words
        var borrow: UInt64 = 0
        for index in value.indices { (borrow, _) = Self.subtract(value[index], m[index], borrow) }
        let mask = CPU.Secret.mark((borrow & (top ^ 1)) &- 1)
        borrow = 0
        for index in value.indices { (borrow, value[index]) = Self.subtract(value[index], m[index] & mask, borrow) }
    }
}

extension Residue.Modulus {
    @inline(__always)
    private static func multiplyAdd(_ a: UInt64, _ b: UInt64, _ c: UInt64, _ d: UInt64) -> (high: UInt64, low: UInt64) {
        parts(UInt128(a) &* UInt128(b) &+ UInt128(c) &+ UInt128(d))
    }

    @inline(__always)
    private static func add(_ a: UInt64, _ b: UInt64, _ carry: UInt64) -> (high: UInt64, low: UInt64) {
        parts(UInt128(a) &+ UInt128(b) &+ UInt128(carry))
    }

    @inline(__always)
    private static func subtract(_ a: UInt64, _ b: UInt64, _ borrow: UInt64) -> (high: UInt64, low: UInt64) {
        let (high, low) = parts(UInt128(a) &- UInt128(b) &- UInt128(borrow))
        return (high & 1, low)
    }

    @inline(__always)
    private static func parts(_ value: UInt128) -> (high: UInt64, low: UInt64) {
        (UInt64(truncatingIfNeeded: value >> 64), UInt64(truncatingIfNeeded: value))
    }
}
