import Byte
import CPU
import Integer
import Residue
import Testing

@Suite
struct `Residue.Modulus Tests` {}

extension `Residue.Modulus Tests` {
    @Test(arguments: [[3], [0, 0, 3], [1, 0, 1], [1, 0, 0, 0, 0, 0, 0, 0, 1], [0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff]] as [[UInt8]])
    func `a modulus of any count of bytes gives residues of that count`(bytes: [UInt8]) throws {
        let modulus = try Residue.Modulus(bigEndian: bytes.span)
        let two: [UInt8] = [2]
        let residue = Residue(bigEndian: two.span, modulo: modulus)
        CPU.Secret.release(bytes.span.bytes)
        let expected = try Integer.Natural(4).quotientAndRemainder(dividingBy: Integer.Natural(bigEndian: [Byte](bitPatterns: bytes))).remainder
        #expect(residue.squared().bytes == expected.bytes(count: bytes.count)?.map(\.bitPattern))
    }

    @Test
    func `moduli are equal when their bytes are`() throws {
        let bytes: [UInt8] = [1, 0, 1]
        let other: [UInt8] = [1, 0, 3]
        #expect(try Residue.Modulus(bigEndian: bytes.span) == Residue.Modulus(bigEndian: bytes.span))
        #expect(try Residue.Modulus(bigEndian: bytes.span) != Residue.Modulus(bigEndian: other.span))
        let longer: [UInt8] = [0, 1, 0, 1]
        #expect(try Residue.Modulus(bigEndian: bytes.span) != Residue.Modulus(bigEndian: longer.span))
    }
}

extension `Residue.Modulus Tests` {
    @Test(arguments: [[], [0], [2], [1, 0, 0, 0, 0, 0, 0, 0, 0]] as [[UInt8]])
    func `an even modulus is refused`(bytes: [UInt8]) {
        #expect(throws: Residue.Modulus.Error.even) { try Residue.Modulus(bigEndian: bytes.span) }
    }

    @Test(arguments: [[1], [0, 0, 0, 0, 0, 0, 0, 0, 1]] as [[UInt8]])
    func `the modulus one is refused`(bytes: [UInt8]) {
        #expect(throws: Residue.Modulus.Error.one) { try Residue.Modulus(bigEndian: bytes.span) }
    }
}
