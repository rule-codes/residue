import Byte
import Integer
import Residue
import Testing

@Suite
struct `Residue Tests` {}

extension `Residue Tests` {
    @Test(arguments: Sample.widths)
    func `bytes made into a residue come back reduced by the modulus`(width: Int) throws {
        var sample = try Sample(width: width)
        for _ in 0..<8 {
            let (residue, number) = sample.pair()
            #expect(try residue.bytes == sample.bytes(number))
        }
    }

    @Test(arguments: Sample.widths)
    func `a sum, a difference, a product and a square equal those of Integer`(width: Int) throws {
        var sample = try Sample(width: width)
        for _ in 0..<8 {
            let (a, x) = sample.pair()
            let (b, y) = sample.pair()
            let reduced = try y.quotientAndRemainder(dividingBy: sample.number).remainder
            #expect(try (a + b).bytes == sample.bytes(x + y))
            #expect(try (a - b).bytes == sample.bytes(x + (sample.number - reduced)))
            #expect(try (a * b).bytes == sample.bytes(x * y))
            #expect(try a.squared().bytes == sample.bytes(x * x))
        }
    }

    @Test(arguments: [0, 1, 31, 33, 64, 100])
    func `bytes shorter and longer than the modulus are reduced`(count: Int) throws {
        var sample = try Sample(width: 256)
        let bytes = Array((sample.next() + sample.next() + sample.next() + sample.next()).prefix(count))
        #expect(try sample.residue(bytes).bytes == sample.bytes(Integer.Natural(bigEndian: [Byte](bitPatterns: bytes))))
    }
}

extension `Residue Tests` {
    @Test(arguments: Sample.widths)
    func `zero, one and the modulus minus one keep the laws of the ring`(width: Int) throws {
        var sample = try Sample(width: width)
        let zero = Residue.zero(modulo: sample.modulus)
        let one = Residue.one(modulo: sample.modulus)
        let last = try sample.residue(sample.number - 1)
        let (value, _) = sample.pair()
        #expect(zero.bytes == [UInt8](repeating: 0, count: sample.count))
        #expect(one.bytes == Integer.Natural(1).bytes(count: sample.count)?.map(\.bitPattern))
        #expect(try last.bytes == sample.bytes(sample.number - 1))
        #expect(try (last + one).bytes == zero.bytes)
        #expect(try (zero - one).bytes == last.bytes)
        #expect(last.squared().bytes == one.bytes)
        #expect(try (value * one).bytes == value.bytes)
        #expect(try (value * zero).bytes == zero.bytes)
        #expect(try (value + zero).bytes == value.bytes)
        #expect(try (value - value).bytes == zero.bytes)
        #expect(sample.residue(sample.number).bytes == zero.bytes)
    }
}

extension `Residue Tests` {
    @Test(arguments: Sample.widths)
    func `a power equals that of Integer, up to 2048 bits with an exponent as wide as the modulus`(width: Int) throws {
        var sample = try Sample(width: width)
        let (base, number) = sample.pair()
        let exponent = width > 2048 ? Array(sample.next().prefix(64)) : sample.next()
        let expected = try number.power(Integer.Natural(bigEndian: [Byte](bitPatterns: exponent)), modulo: sample.number)
        #expect(try base.power(exponent.span).bytes == sample.bytes(expected))
    }

    @Test
    func `powers with short exponents equal those of Integer`() throws {
        var sample = try Sample(width: 256)
        for count in 0..<12 {
            let (base, number) = sample.pair()
            let exponent = Array(sample.next().prefix(count))
            let expected = try number.power(Integer.Natural(bigEndian: [Byte](bitPatterns: exponent)), modulo: sample.number)
            #expect(try base.power(exponent.span).bytes == sample.bytes(expected))
        }
    }
}

extension `Residue Tests` {
    @Test(arguments: Sample.widths)
    func `an exponent of all zeros gives one`(width: Int) throws {
        var sample = try Sample(width: width)
        let (base, _) = sample.pair()
        let one = Residue.one(modulo: sample.modulus)
        let zeros = [UInt8](repeating: 0, count: 8)
        #expect(base.power(zeros.span).bytes == one.bytes)
        #expect(Residue.zero(modulo: sample.modulus).power(zeros.span).bytes == one.bytes)
    }

    @Test(arguments: Sample.widths)
    func `an exponent of all ones equals that of Integer`(width: Int) throws {
        var sample = try Sample(width: width)
        let (base, number) = sample.pair()
        let ones = [UInt8](repeating: 0xff, count: 32)
        let expected = try number.power(Integer.Natural(bigEndian: [Byte](bitPatterns: ones)), modulo: sample.number)
        #expect(try base.power(ones.span).bytes == sample.bytes(expected))
    }

    @Test(arguments: Sample.widths)
    func `zero, one and the modulus minus one have their known powers`(width: Int) throws {
        let sample = try Sample(width: width)
        let zero = Residue.zero(modulo: sample.modulus)
        let one = Residue.one(modulo: sample.modulus)
        let last = try sample.residue(sample.number - 1)
        let odd: [UInt8] = [1, 1]
        let even: [UInt8] = [1, 0]
        #expect(zero.power(odd.span).bytes == zero.bytes)
        #expect(one.power(odd.span).bytes == one.bytes)
        #expect(last.power(odd.span).bytes == last.bytes)
        #expect(last.power(even.span).bytes == one.bytes)
    }
}

extension `Residue Tests` {
    @Test
    func `residues of two moduli have no sum, difference or product`() throws {
        let first = try Sample(width: 256)
        let second = try Sample(width: 1024)
        let a = Residue.one(modulo: first.modulus)
        let b = Residue.one(modulo: second.modulus)
        #expect(throws: Residue.Error.mismatch) { try a + b }
        #expect(throws: Residue.Error.mismatch) { try b + a }
        #expect(throws: Residue.Error.mismatch) { try a - b }
        #expect(throws: Residue.Error.mismatch) { try a * b }
    }
}
