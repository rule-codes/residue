#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Residue
    import Testing

    extension Allocations {
        static let modulusBytes = [UInt8](repeating: 0xff, count: 32)
        static let valueBytes = [UInt8](repeating: 0x5a, count: 32)
        static let modulus: Residue.Modulus = {
            do throws(Residue.Modulus.Error) {
                return try Residue.Modulus(bigEndian: modulusBytes.span)
            } catch {
                preconditionFailure("An odd number above one is a modulus: \(error)")
            }
        }()
        static let residue = Residue(bigEndian: valueBytes.span, modulo: modulus)
        static let equal: Residue.Condition = {
            do throws(Residue.Error) {
                return try residue.equals(residue)
            } catch {
                preconditionFailure("A residue has the modulus of itself: \(error)")
            }
        }()

        @Test
        func `Residue Modulus by hand`() {
            let (bytes, modulus) = (Self.modulusBytes, Self.modulus)
            Self.record("Residue.Modulus.init(bigEndian:)", expected: 4) {
                do throws(Residue.Modulus.Error) { Benchmark.consume(try Residue.Modulus(bigEndian: bytes.span)) } catch {}
            }
            Self.record("Residue.Modulus.==(_:_:)", expected: 0) { Benchmark.consume(modulus == modulus) }
        }

        @Test
        func `Residue made and read by hand`() {
            let (bytes, modulus, residue) = (Self.valueBytes, Self.modulus, Self.residue)
            Self.record("Residue.zero(modulo:)", expected: 1) { Benchmark.consume(Residue.zero(modulo: modulus)) }
            Self.record("Residue.one(modulo:)", expected: 1) { Benchmark.consume(Residue.one(modulo: modulus)) }
            Self.record("Residue.init(bigEndian:modulo:)", expected: 3) {
                Benchmark.consume(Residue(bigEndian: bytes.span, modulo: modulus))
            }
            Self.record("Residue.bytes", expected: 3) { Benchmark.consume(residue.bytes) }
        }

        @Test
        func `Residue arithmetic by hand`() {
            let (bytes, residue) = (Self.valueBytes, Self.residue)
            Self.record("Residue.+(_:_:)", expected: 1) {
                do throws(Residue.Error) { Benchmark.consume(try residue + residue) } catch {}
            }
            Self.record("Residue.-(_:_:)", expected: 1) {
                do throws(Residue.Error) { Benchmark.consume(try residue - residue) } catch {}
            }
            Self.record("Residue.*(_:_:)", expected: 1) {
                do throws(Residue.Error) { Benchmark.consume(try residue * residue) } catch {}
            }
            Self.record("Residue.squared()", expected: 1) { Benchmark.consume(residue.squared()) }
            Self.record("Residue.power(_:)", expected: 4) { Benchmark.consume(residue.power(bytes.span)) }
        }

        @Test
        func `Residue Condition by hand`() {
            let (residue, equal) = (Self.residue, Self.equal)
            Self.record("Residue.equals(_:)", expected: 0) {
                do throws(Residue.Error) { Benchmark.consume(try residue.equals(residue)) } catch {}
            }
            Self.record("Residue.Condition.released", expected: 0) { Benchmark.consume(equal.released) }
            Self.record("Residue.Condition.choose(_:otherwise:)", expected: 1) {
                do throws(Residue.Error) { Benchmark.consume(try equal.choose(residue, otherwise: residue)) } catch {}
            }
        }
    }
#endif
