import Binary
import IETF_RFC_4648
public import ISO_9899_String
public import Kernel
public import String
import String_ASCII

extension File {

    @frozen public struct Name: Sendable, Equatable, Hashable {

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
            let hex = units.hexadecimal()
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
            for i in (0..<span.count) {
                bytes.append(span[i])
            }
            return File.Name(units: bytes)
        }
    }
}

extension File.Name {

    @inlinable
    public func component() throws(Path::Path.Component.Error) -> File.Path.Component {
        try File.Path.Component(platformNative: units)
    }
}

extension File.Name {

    internal var entryComponent: File.Path.Component {
        File.Path.Component(unchecked: units.span)
    }
}

extension File.Name {

    @inlinable
    public borrowing func withSpan<R: ~Copyable, E: Swift.Error>(
        _ body: (Swift.Span<Path::Path.Char>) throws(E) -> R
    ) throws(E) -> R {
        try body(units.span)
    }
}

extension File.Name: Binary.Serializable {

    @inlinable
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ value: Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        var tmp: [UInt8] = []
        value.units.transcode(into: &tmp)
        buffer.append(contentsOf: tmp.map(Byte.init(bitPattern:)))
    }
}
