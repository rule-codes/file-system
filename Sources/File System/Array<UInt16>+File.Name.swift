extension [UInt16] {

    @available(
        *,
        deprecated,
        message: "Use `name.withSpan { span in Array(span) }` (Windows) for cross-platform zero-copy access; this Windows-only allocating convenience is superseded."
    )
    @inlinable
    public init?(copying fileName: File.Name) {
        #if os(Windows)
            self = fileName.units
        #else
            return nil
        #endif
    }
}
