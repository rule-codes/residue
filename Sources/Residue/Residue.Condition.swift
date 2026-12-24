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

    public func choose(_ first: Residue, otherwise second: Residue) -> Residue {
        precondition(first.modulus == second.modulus, "both residues have the same modulus")
        let mask = CPU.Secret.mark(mask)
        CPU.Secret.mark(first.words.span.bytes)
        CPU.Secret.mark(second.words.span.bytes)
        var words = second.words
        for index in words.indices { words[index] ^= mask & (words[index] ^ first.words[index]) }
        return Residue(words: words, modulus: first.modulus)
    }
}

extension Residue {
    public func equals(_ other: Self) -> Condition {
        precondition(modulus == other.modulus, "both residues have the same modulus")
        CPU.Secret.mark(words.span.bytes)
        CPU.Secret.mark(other.words.span.bytes)
        var difference: UInt64 = 0
        for index in words.indices { difference |= words[index] ^ other.words[index] }
        return Condition(zero: difference)
    }
}
