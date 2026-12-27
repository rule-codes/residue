import Integer
import Residue
import Testing

@Suite
struct `Residue.Condition Tests` {}

extension `Residue.Condition Tests` {
    @Test(arguments: Sample.widths)
    func `equal residues hold and choose the first, others choose the second`(width: Int) throws {
        var sample = try Sample(width: width)
        let (a, _) = sample.pair()
        let (b, _) = sample.pair()
        #expect(try a.equals(a).released)
        #expect(try !a.equals(b).released)
        #expect(try a.equals(a).choose(a, otherwise: b).bytes == a.bytes)
        #expect(try a.equals(b).choose(a, otherwise: b).bytes == b.bytes)
    }
}

extension `Residue.Condition Tests` {
    @Test(arguments: Sample.widths)
    func `a difference in one bit of any word is seen`(width: Int) throws {
        let sample = try Sample(width: width)
        let zero = Residue.zero(modulo: sample.modulus)
        for shift in stride(from: 0, to: width - 1, by: 63) {
            #expect(try !sample.residue(Integer.Natural(1) << shift).equals(zero).released)
        }
        #expect(try sample.residue(sample.number).equals(zero).released)
    }
}

extension `Residue.Condition Tests` {
    @Test
    func `residues of two moduli are neither compared nor chosen between`() throws {
        let first = try Sample(width: 256)
        let second = try Sample(width: 1024)
        let a = Residue.one(modulo: first.modulus)
        let b = Residue.one(modulo: second.modulus)
        let equal = try a.equals(a)
        #expect(throws: Residue.Error.mismatch) { try a.equals(b) }
        #expect(throws: Residue.Error.mismatch) { try equal.choose(a, otherwise: b) }
        #expect(throws: Residue.Error.mismatch) { try equal.choose(b, otherwise: a) }
    }
}
