extension [UInt8] {

    @available(
        *,
        deprecated,
        message: "Use `name.withSpan { span in Array(span) }` (POSIX) for cross-platform zero-copy access; this POSIX-only allocating convenience is superseded."
    )
    @inlinable
    public init?(copying fileName: File.Name) {
        #if os(Windows)
            return nil
        #else
            self = fileName.units
        #endif
    }
}
