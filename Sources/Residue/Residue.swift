import CPU

public struct Residue: Sendable {
    public let modulus: Modulus
    let words: [UInt64]

    init(words: [UInt64], modulus: Modulus) {
        self.modulus = modulus
        self.words = words
    }
}

extension Residue {
    public static func zero(modulo modulus: Modulus) -> Self {
        Self(words: [UInt64](repeating: 0, count: modulus.count), modulus: modulus)
    }

    public static func one(modulo modulus: Modulus) -> Self {
        modulus.mark()
        let one = modulus.one
        return Self(words: one.indices.map { one[$0] }, modulus: modulus)
    }

    public init(bigEndian bytes: Span<UInt8>, modulo modulus: Modulus) {
        CPU.Secret.mark(bytes.bytes)
        modulus.mark()
        let count = modulus.count
        var result = [UInt64](repeating: 0, count: count)
        var room = [UInt64](repeating: 0, count: count)
        var limbs = [UInt64](repeating: 0, count: count)
        var value = result.mutableSpan
        var scratch = room.mutableSpan
        var part = limbs.mutableSpan
        var start = 0
        var end = bytes.count % (count * 8)
        while start < bytes.count {
            Modulus.read(bytes.extracting(start..<end), into: &part)
            modulus.multiply(&part, by: modulus.square, scratch: &scratch)
            modulus.multiply(&value, by: modulus.square, scratch: &scratch)
            modulus.add(value.span, part.span, into: &scratch)
            for index in value.indices { value[index] = scratch[index] }
            start = end
            end += count * 8
        }
        self.init(words: result, modulus: modulus)
    }

    public var bytes: [UInt8] {
        CPU.Secret.mark(words.span.bytes)
        modulus.mark()
        var unit = [UInt64](repeating: 0, count: words.count)
        unit[0] = 1
        let standard = multiplied(by: unit.span).words
        var bytes = [UInt8](repeating: 0, count: modulus.length)
        var span = bytes.mutableSpan
        for index in span.indices {
            let place = span.count - (index + 1)
            span[index] = UInt8(truncatingIfNeeded: standard[place / 8] >> UInt64(place % 8 * 8))
        }
        return bytes
    }
}

extension Residue {
    public static func + (lhs: Self, rhs: Self) -> Self {
        precondition(lhs.modulus == rhs.modulus, "both residues have the same modulus")
        CPU.Secret.mark(lhs.words.span.bytes)
        CPU.Secret.mark(rhs.words.span.bytes)
        lhs.modulus.mark()
        var sum = [UInt64](repeating: 0, count: lhs.words.count)
        var span = sum.mutableSpan
        lhs.modulus.add(lhs.words.span, rhs.words.span, into: &span)
        return Self(words: sum, modulus: lhs.modulus)
    }

    public static func - (lhs: Self, rhs: Self) -> Self {
        precondition(lhs.modulus == rhs.modulus, "both residues have the same modulus")
        CPU.Secret.mark(lhs.words.span.bytes)
        CPU.Secret.mark(rhs.words.span.bytes)
        lhs.modulus.mark()
        var difference = [UInt64](repeating: 0, count: lhs.words.count)
        var span = difference.mutableSpan
        lhs.modulus.subtract(lhs.words.span, rhs.words.span, into: &span)
        return Self(words: difference, modulus: lhs.modulus)
    }

    public static func * (lhs: Self, rhs: Self) -> Self {
        precondition(lhs.modulus == rhs.modulus, "both residues have the same modulus")
        CPU.Secret.mark(lhs.words.span.bytes)
        CPU.Secret.mark(rhs.words.span.bytes)
        lhs.modulus.mark()
        return lhs.multiplied(by: rhs.words.span)
    }

    public func squared() -> Self {
        CPU.Secret.mark(words.span.bytes)
        modulus.mark()
        return multiplied(by: words.span)
    }

    private func multiplied(by other: Span<UInt64>) -> Self {
        var product = [UInt64](repeating: 0, count: words.count)
        var span = product.mutableSpan
        modulus.multiply(words.span, other, into: &span)
        return Self(words: product, modulus: modulus)
    }
}

extension Residue {
    public func power(_ exponent: Span<UInt8>) -> Self {
        CPU.Secret.mark(words.span.bytes)
        modulus.mark()
        CPU.Secret.mark(exponent.bytes)
        let count = words.count
        var result = [UInt64](repeating: 0, count: count)
        var room = [UInt64](repeating: 0, count: count)
        var factor = [UInt64](repeating: 0, count: count)
        var table = [UInt64](repeating: 0, count: 16 * count)
        var value = result.mutableSpan
        var scratch = room.mutableSpan
        var chosen = factor.mutableSpan
        var powers = table.mutableSpan
        for index in value.indices { value[index] = modulus.one[index] }
        for entry in 0..<16 {
            for index in value.indices { powers[entry * count + index] = value[index] }
            modulus.multiply(&value, by: words.span, scratch: &scratch)
        }
        for index in value.indices { value[index] = modulus.one[index] }
        for index in exponent.indices {
            for half in 0..<2 {
                for _ in 0..<4 { modulus.square(&value, scratch: &scratch) }
                let digit = UInt64(exponent[index] >> UInt8(4 - 4 * half) & 15)
                for index in chosen.indices { chosen[index] = 0 }
                for entry in 0..<16 {
                    let mask = Condition(zero: UInt64(entry) ^ digit).mask
                    for index in chosen.indices { chosen[index] |= powers[entry * count + index] & mask }
                }
                modulus.multiply(&value, by: chosen.span, scratch: &scratch)
            }
        }
        return Self(words: result, modulus: modulus)
    }
}
