import CPU

extension Residue {
    enum Words {}
}

extension Residue.Words {
    @inline(__always)
    static func copy(_ other: Span<UInt64>, to value: inout MutableSpan<UInt64>, at start: Int = 0) {
        for index in other.indices { value[start &+ index] = other[index] }
    }

    @inline(__always)
    static func replace(
        _ value: inout MutableSpan<UInt64>,
        by other: Span<UInt64>,
        at start: Int = 0,
        where mask: UInt64
    ) {
        for index in value.indices { value[index] ^= mask & (value[index] ^ other[start &+ index]) }
    }

    @inline(__always)
    static func difference(_ first: Span<UInt64>, _ second: Span<UInt64>) -> UInt64 {
        var difference: UInt64 = 0
        for index in first.indices { difference |= first[index] ^ second[index] }
        return difference
    }
}

extension Residue.Words {
    @inline(__always)
    static func add(_ other: Span<UInt64>, where mask: UInt64 = .max, to value: inout MutableSpan<UInt64>) -> UInt64 {
        var carry: UInt64 = 0
        for index in value.indices {
            (carry, value[index]) = parts(UInt128(value[index]) &+ UInt128(other[index] & mask) &+ UInt128(carry))
        }
        return carry
    }

    @inline(__always)
    static func subtract(_ other: Span<UInt64>, from value: inout MutableSpan<UInt64>) -> UInt64 {
        var borrow: UInt64 = 0
        for index in value.indices {
            (borrow, value[index]) = parts(UInt128(value[index]) &- UInt128(other[index]) &- UInt128(borrow))
            borrow &= 1
        }
        return borrow
    }

    @inline(__always)
    static func multiplyAdd(_ a: UInt64, _ b: UInt64, _ c: UInt64, _ d: UInt64) -> (high: UInt64, low: UInt64) {
        parts(UInt128(a) &* UInt128(b) &+ UInt128(c) &+ UInt128(d))
    }

    @inline(__always)
    static func parts(_ value: UInt128) -> (high: UInt64, low: UInt64) {
        (UInt64(truncatingIfNeeded: value >> 64), UInt64(truncatingIfNeeded: value))
    }
}
