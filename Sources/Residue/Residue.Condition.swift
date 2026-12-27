import CPU

extension Residue {
    public struct Condition: Sendable {
        let mask: UInt64

        init(zero word: UInt64) {
            mask = CPU.Secret.mark(((word | (0 &- word)) >> 63) &- 1)
        }
    }
}

extension Residue.Condition {
    public var released: Bool { CPU.Secret.release(mask) != 0 }

    @inlinable
    public func choose(_ first: Residue, otherwise second: Residue) throws(Residue.Error) -> Residue {
        guard first.modulus == second.modulus else { throw .mismatch }
        return second.replaced(by: first.words, where: self)
    }
}

extension Residue {
    @inlinable
    public func equals(_ other: Self) throws(Error) -> Condition {
        guard modulus == other.modulus else { throw .mismatch }
        return compared(to: other)
    }

    @usableFromInline
    func compared(to other: Self) -> Condition {
        Condition(zero: Words.difference(words.span.secret, other.words.span.secret))
    }

    @usableFromInline
    func replaced(by other: [UInt64], where condition: Condition) -> Self {
        let (a, b, mask) = (words.span.secret, other.span.secret, CPU.Secret.mark(condition.mask))
        var words = [UInt64](repeating: 0, count: a.count)
        var span = words.mutableSpan
        Words.copy(a, to: &span)
        Words.replace(&span, by: b, where: mask)
        return Self(words: words, modulus: modulus)
    }
}
