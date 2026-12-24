import CPU

extension Residue {
    public struct Modulus: Hashable, Sendable {
        private let numbers: [UInt64]
        let length: Int
    }
}

extension Residue.Modulus {
    public init(bigEndian bytes: Span<UInt8>) throws(Error) {
        let count = (bytes.count + 7) / 8
        var words = [UInt64](repeating: 0, count: count)
        var span = words.mutableSpan
        Self.read(bytes, into: &span)
        guard let low = words.first, low & 1 == 1 else { throw .even }
        guard low != 1 || words.dropFirst().contains(where: { $0 != 0 }) else { throw .one }

        var inverse = low
        for _ in 0..<5 { inverse = inverse &* (2 &- low &* inverse) }

        var one = [UInt64](repeating: 0, count: count)
        one[0] = 1
        let start = Self(numbers: words + one + one + [0 &- inverse], length: bytes.count)
        for _ in 0..<(64 * count) { one = start.doubled(one) }

        var square = one
        for _ in 0..<count { square = start.doubled(square) }
        var value = square.mutableSpan
        var room = words
        var scratch = room.mutableSpan
        for _ in 0..<6 { start.square(&value, scratch: &scratch) }
        self.init(numbers: words + one + square + [0 &- inverse], length: bytes.count)
    }

    static func read(_ bytes: Span<UInt8>, into words: inout MutableSpan<UInt64>) {
        for index in words.indices { words[index] = 0 }
        for index in bytes.indices {
            words[index / 8] |= UInt64(bytes[bytes.count - (index + 1)]) << UInt64(index % 8 * 8)
        }
    }

    private func doubled(_ value: [UInt64]) -> [UInt64] {
        var result = value
        var span = result.mutableSpan
        add(value.span, to: &span)
        return result
    }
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

    func add(_ other: Span<UInt64>, to value: inout MutableSpan<UInt64>) {
        var carry: UInt64 = 0
        for index in value.indices { (carry, value[index]) = Self.add(value[index], other[index], carry) }
        reduce(&value, top: carry)
    }

    func subtract(_ other: Span<UInt64>, from value: inout MutableSpan<UInt64>) {
        let m = words
        var borrow: UInt64 = 0
        for index in value.indices { (borrow, value[index]) = Self.subtract(value[index], other[index], borrow) }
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
