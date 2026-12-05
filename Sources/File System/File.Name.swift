import Binary
public import ISO_9899_String
public import Kernel
import IETF_RFC_4648

extension File {

    public struct Name: Sendable, Equatable, Hashable {

        @usableFromInline
        package let units: [Path.Char]

        @usableFromInline
        internal init(units: [Path.Char]) {
            self.units = units
        }
    }
}

extension File.Name {

    @usableFromInline
    internal var isDotOrDotDot: Bool {
        units == [0x2E] || units == [0x2E, 0x2E]
    }

    @inlinable
    public var isHiddenByDotPrefix: Bool {
        units.first == 0x2E
    }
}

extension Swift.String {

    @inlinable
    public init?(_ fileName: File.Name) {
        guard let decoded = Self.strict(platformNative: fileName.units) else {
            return nil
        }
        self = decoded
    }

    @inlinable
    public init(lossy fileName: File.Name) {
        self = Self.lossy(platformNative: fileName.units)
    }

    @inlinable
    public init(validating fileName: File.Name) throws(File.Name.Decode.Error) {
        guard let decoded = Swift.String(fileName) else {
            throw File.Name.Decode.Error(name: fileName)
        }
        self = decoded
    }
}

extension File.Name: CustomStringConvertible {
    public var description: Swift.String {
        Swift.String(self) ?? Swift.String(lossy: self)
    }
}

extension File.Name: CustomDebugStringConvertible {

    public var debugDescription: Swift.String {
        if let str = Swift.String(self) {
            return "File.Name(\"\(str)\")"
        } else {
            let hex = units.platformNativeHex(uppercase: true)
            #if os(Windows)
                return "File.Name(invalidUTF16: [\(hex)])"
            #else
                return "File.Name(invalidUTF8: [\(hex)])"
            #endif
        }
    }
}

extension File.Name {

    @inlinable
    public init(from entry: Kernel.Directory.Entry) {
        self = entry.withName { view in
            let span = view.span
            var bytes: [Path::Path.Char] = []
            bytes.reserveCapacity(span.count)
            (0..<span.count).forEach { i in
                bytes.append(span[i])
            }
            return File.Name(units: bytes)
        }
    }
}

extension File.Name {

    /// The name as a path component; an error when it is not valid in the platform's encoding.
    @inlinable
    public func component() throws(Path::Path.Component.Error) -> File.Path.Component {
        try File.Path.Component(platformNative: units)
    }

    @available(*, deprecated, renamed: "component()")
    @inlinable
    public func asPathComponent() throws(Path::Path.Component.Error) -> File.Path.Component {
        try component()
    }
}

extension File.Name {

    /// The name as a path component, whatever its encoding. A name read from a directory is never empty
    /// and never holds a separator or NUL, so it always names a child of that directory.
    internal var entryComponent: File.Path.Component {
        File.Path.Component(unchecked: units.span)
    }
}

extension File.Name {

    /// Runs `body` on the name's code units, in the platform's encoding: UTF-8 bytes, or UTF-16 units on
    /// Windows.
    @inlinable
    public borrowing func withSpan<R: ~Copyable, E: Swift.Error>(
        _ body: (Swift.Span<Path::Path.Char>) throws(E) -> R
    ) throws(E) -> R {
        try body(units.span)
    }

    @available(*, deprecated, renamed: "withSpan(_:)")
    @inlinable
    public borrowing func withCodeUnits<R: ~Copyable, E: Swift.Error>(
        _ body: (Swift.Span<Path::Path.Char>) throws(E) -> R
    ) throws(E) -> R {
        try withSpan(body)
    }
}

extension File.Name {

    /// Runs `body` on the name as UTF-8 bytes, transcoded from UTF-16 on Windows.
    @inlinable
    // swift-linter:disable:next compound identifier
    // REASON: the name of the standard library's String.withUTF8(_:), which borrows the same bytes.
    public func withUTF8<R, E: Swift.Error>(
        _ body: ([UInt8]) throws(E) -> R
    ) throws(E) -> R {
        try body(units.utf8Bytes)
    }

    @available(*, deprecated, renamed: "withUTF8(_:)")
    @inlinable
    public func withUTF8Bytes<R, E: Swift.Error>(
        _ body: ([UInt8]) throws(E) -> R
    ) throws(E) -> R {
        try withUTF8(body)
    }
}

extension File.Name {

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; `posixBytes` exposed POSIX-specific byte storage and returned nil on Windows."
    )
    @inlinable
    public var posixBytes: [UInt8]? {
        #if os(Windows)
            return nil
        #else
            return units
        #endif
    }

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; `windowsCodeUnits` exposed Windows-specific code-unit storage and returned nil on POSIX."
    )
    @inlinable
    public var windowsCodeUnits: [UInt16]? {
        #if os(Windows)
            return units
        #else
            return nil
        #endif
    }

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; bridge to UnsafeBufferPointer inside the closure if required."
    )
    @inlinable
    public func withUnsafeUTF8Bytes<R, E: Swift.Error>(
        _ body: (UnsafeBufferPointer<UInt8>) throws(E) -> R
    ) throws(E) -> R? {
        #if os(Windows)
            return nil
        #else
            return try units.withUnsafeBufferPointer(body)
        #endif
    }

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; bridge to UnsafeBufferPointer inside the closure if required."
    )
    @inlinable
    public func withUnsafeCodeUnits<R, E: Swift.Error>(
        _ body: (UnsafeBufferPointer<UInt16>) throws(E) -> R
    ) throws(E) -> R? {
        #if os(Windows)
            return unsafe try units.withUnsafeBufferPointer(body)
        #else
            return nil
        #endif
    }

    #if !os(Windows)

        @available(
            *,
            deprecated,
            message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; the Windows-shaped `withCodeUnits` returning `R?` is superseded by `withSpan`, which returns `R`."
        )
        @inlinable
        public func withCodeUnits<R>(
            _ body: (Swift.Span<UInt16>) -> R
        ) -> R? {
            return nil
        }

        @available(
            *,
            deprecated,
            message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; the Windows-shaped `withCodeUnits` returning `R?` is superseded by `withSpan`, which returns `R`."
        )
        @inlinable
        public func withCodeUnits<R, E: Swift.Error>(
            _ body: (Swift.Span<UInt16>) throws(E) -> R
        ) throws(E) -> R? {
            return nil
        }
    #endif
}

extension File.Name {

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; `withBytes` was POSIX-only."
    )
    @inlinable
    public func withBytes<R>(
        _ body: (Swift.Span<UInt8>) -> R
    ) -> R? {
        #if os(Windows)
            return nil
        #else
            return body(units.span)
        #endif
    }

    @available(
        *,
        deprecated,
        message: "Use `withSpan { span in ... }` for cross-platform zero-copy access; `withBytes` was POSIX-only."
    )
    @inlinable
    public func withBytes<R, E: Swift.Error>(
        _ body: (Swift.Span<UInt8>) throws(E) -> R
    ) throws(E) -> R? {
        #if os(Windows)
            return nil
        #else
            return try body(units.span)
        #endif
    }
}

extension File.Name: Binary.Serializable {

    @inlinable
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ value: Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        var tmp: [UInt8] = []
        value.units.appendUTF8(into: &tmp)
        buffer.append(contentsOf: tmp.map(Byte.init(bitPattern:)))
    }
}
