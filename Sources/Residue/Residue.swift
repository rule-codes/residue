import CPU

public struct Residue: Sendable {
    public let modulus: Modulus
    @usableFromInline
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
        var words = [UInt64](repeating: 0, count: modulus.count)
        var span = words.mutableSpan
        Words.copy(modulus.one, to: &span)
        return Self(words: words, modulus: modulus)
    }

    public init(bigEndian bytes: Span<UInt8>, modulo modulus: Modulus) {
        let count = modulus.count
        var result = [UInt64](repeating: 0, count: count)
        var room = [UInt64](repeating: 0, count: count)
        var limbs = [UInt64](repeating: 0, count: count)
        var value = result.mutableSpan
        var scratch = room.mutableSpan
        var part = limbs.mutableSpan
        var rest = bytes.secret
        while !rest.isEmpty {
            let last = rest.count % (8 * count)
            let size = last == 0 ? 8 * count : last
            Modulus.read(rest.extracting(first: size), into: &part)
            modulus.multiply(&part, by: modulus.square, scratch: &scratch)
            modulus.multiply(&value, by: modulus.square, scratch: &scratch)
            modulus.add(part.span, to: &value)
            rest = rest.extracting(droppingFirst: size)
        }
        self.init(words: result, modulus: modulus)
    }

    public var bytes: [UInt8] {
        let unit = modulus.unit
        let standard = multiplied(by: unit.span).words
        var bytes = [UInt8](repeating: 0, count: modulus.length)
        var span = bytes.mutableSpan
        for index in span.indices {
            let place = span.count - (index + 1)
            span[index] = UInt8(truncatingIfNeeded: standard[place / 8] >> UInt64(truncatingIfNeeded: place % 8 * 8))
        }
        return bytes
    }
}

extension Residue {
    @inlinable
    public static func + (lhs: Self, rhs: Self) throws(Error) -> Self {
        guard lhs.modulus == rhs.modulus else { throw .mismatch }
        return lhs.adding(rhs)
    }

    @inlinable
    public static func - (lhs: Self, rhs: Self) throws(Error) -> Self {
        guard lhs.modulus == rhs.modulus else { throw .mismatch }
        return lhs.subtracting(rhs)
    }

    @inlinable
    public static func * (lhs: Self, rhs: Self) throws(Error) -> Self {
        guard lhs.modulus == rhs.modulus else { throw .mismatch }
        return lhs.multiplied(by: rhs)
    }

    public func squared() -> Self { multiplied(by: words.span) }
}

extension Residue {
    @usableFromInline
    func adding(_ other: Self) -> Self {
        let (a, b) = (words.span.secret, other.words.span.secret)
        var sum = [UInt64](repeating: 0, count: a.count)
        var span = sum.mutableSpan
        Words.copy(a, to: &span)
        modulus.add(b, to: &span)
        return Self(words: sum, modulus: modulus)
    }

    @usableFromInline
    func subtracting(_ other: Self) -> Self {
        let (a, b) = (words.span.secret, other.words.span.secret)
        var difference = [UInt64](repeating: 0, count: a.count)
        var span = difference.mutableSpan
        Words.copy(a, to: &span)
        modulus.subtract(b, from: &span)
        return Self(words: difference, modulus: modulus)
    }

    @usableFromInline
    func multiplied(by other: Self) -> Self { multiplied(by: other.words.span) }

    private func multiplied(by other: Span<UInt64>) -> Self {
        let (a, b) = (words.span.secret, other.secret)
        var product = [UInt64](repeating: 0, count: a.count)
        var span = product.mutableSpan
        modulus.multiply(a, b, into: &span)
        return Self(words: product, modulus: modulus)
    }
}

extension Residue {
    public func power(_ exponent: Span<UInt8>) -> Self {
        let count = modulus.count
        let (base, digits) = (words.span.secret, exponent.secret)
        var result = [UInt64](repeating: 0, count: count)
        var room = [UInt64](repeating: 0, count: count)
        var factor = [UInt64](repeating: 0, count: count)
        var table = [UInt64](repeating: 0, count: 16 * count)
        var value = result.mutableSpan
        var scratch = room.mutableSpan
        var chosen = factor.mutableSpan
        var powers = table.mutableSpan
        Words.copy(modulus.one, to: &value)
        for entry in 0..<16 {
            Words.copy(value.span, to: &powers, at: entry * count)
            modulus.multiply(&value, by: base, scratch: &scratch)
        }
        Words.copy(modulus.one, to: &value)
        for index in digits.indices {
            for half in 0..<2 {
                for _ in 0..<4 { modulus.square(&value, scratch: &scratch) }
                let digit = UInt64(digits[index] >> UInt8(4 - 4 * half) & 15)
                for entry in 0..<16 {
                    let mask = Condition(zero: UInt64(entry) ^ digit).mask
                    Words.replace(&chosen, by: powers.span, at: entry * count, where: mask)
                }
                modulus.multiply(&value, by: chosen.span, scratch: &scratch)
            }
        }
        return Self(words: result, modulus: modulus)
    }
}

@available(*, unavailable, message: "the words are secret: compare with equals(_:), which takes the same time for any two values")
extension Residue: Equatable {}

@available(*, unavailable, message: "a hash of the words would tell of the secret")
extension Residue: Hashable {}
