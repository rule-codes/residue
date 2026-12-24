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
        #expect(a.equals(a).released)
        #expect(!a.equals(b).released)
        #expect(a.equals(a).choose(a, otherwise: b).bytes == a.bytes)
        #expect(a.equals(b).choose(a, otherwise: b).bytes == b.bytes)
    }
}

extension `Residue.Condition Tests` {
    @Test(arguments: Sample.widths)
    func `a difference in one bit of any word is seen`(width: Int) throws {
        let sample = try Sample(width: width)
        let zero = Residue.zero(modulo: sample.modulus)
        for shift in stride(from: 0, to: width - 1, by: 63) {
            #expect(!sample.residue(Integer.Natural(1) << shift).equals(zero).released)
        }
        #expect(sample.residue(sample.number).equals(zero).released)
    }
}
