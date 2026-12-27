import CPU

extension Span where Element: ConvertibleToBytes {
    var secret: Self {
        @_lifetime(copy self)
        get {
            CPU.Secret.mark(bytes)
            return self
        }
    }
}
