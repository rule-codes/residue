import Byte
import CPU
import Integer
import Random
import Residue

struct Sample {
    static let widths = [256, 1024, 2048, 3072, 4096]

    let number: Integer.Natural
    let modulus: Residue.Modulus
    let count: Int
    var generator: Random.Splitmix64

    init(width: Int) throws {
        count = width / 8
        generator = Random.Splitmix64(seed: UInt64(width))
        var bytes = Self.bytes(count: count, using: &generator)
        bytes[0] |= 0x80
        bytes[count - 1] |= 1
        number = Integer.Natural(bigEndian: [Byte](bitPatterns: bytes))
        modulus = try Residue.Modulus(bigEndian: bytes.span)
        CPU.Secret.release(bytes.span.bytes)
    }

    mutating func next() -> [UInt8] { Self.bytes(count: count, using: &generator) }

    mutating func pair() -> (residue: Residue, number: Integer.Natural) {
        let bytes = next()
        return (residue(bytes), Integer.Natural(bigEndian: [Byte](bitPatterns: bytes)))
    }

    func residue(_ bytes: [UInt8]) -> Residue {
        let residue = Residue(bigEndian: bytes.span, modulo: modulus)
        CPU.Secret.release(bytes.span.bytes)
        return residue
    }

    func residue(_ value: Integer.Natural) -> Residue { residue(value.bytes.map(\.bitPattern)) }

    func bytes(_ value: Integer.Natural) throws -> [UInt8]? {
        try value.quotientAndRemainder(dividingBy: number).remainder.bytes(count: count)?.map(\.bitPattern)
    }

    private static func bytes(count: Int, using generator: inout Random.Splitmix64) -> [UInt8] {
        (0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
    }
}
