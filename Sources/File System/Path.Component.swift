public import ISO_9899_String
public import Kernel
public import Path

extension Path.Component {

    /// The portable bound on a component's length, in UTF-8 bytes.
    ///
    /// APFS and ext4 bound a name at 255 UTF-8 bytes (`NAME_MAX`); NTFS bounds it at 255 UTF-16 code
    /// units. A scalar never takes fewer UTF-8 bytes than UTF-16 units (1–4 bytes against 1–2 units),
    /// so 255 UTF-8 bytes is the stricter of the two and holds on all three.
    public static let limit: Int = 255

    /// The component cut to at most `bytes` UTF-8 bytes, on a character boundary, or `nil` when not
    /// even its first character fits.
    ///
    /// A component that already fits comes back unchanged. The cut keeps the characters as they are,
    /// so a cut name may end in a space or a dot: a caller that prefers to cut at a word does so on the
    /// result, then makes it portable again with ``init(cleaning:)``.
    public func bounded(to bytes: Cardinal = Cardinal(UInt(Path.Component.limit))) -> Path.Component? {
        let bytes = Int(clamping: bytes)
        let text = string
        guard text.utf8.count > bytes else {
            return self
        }
        var end = text.startIndex
        while end < text.endIndex {
            let next = text.index(after: end)
            guard text.utf8.distance(from: text.startIndex, to: next) <= bytes else {
                break
            }
            end = next
        }
        guard end > text.startIndex else {
            return nil
        }
        return Path.Component(unchecked: Swift.String(text[..<end]))
    }

    @available(*, deprecated, message: "rewrite: bounded(to: Cardinal(UInt(clamping: $0)))")
    @_disfavoredOverload
    public func bounded<Bytes: BinaryInteger>(to bytes: Bytes) -> Path.Component? {
        bounded(to: Cardinal(UInt(clamping: bytes)))
    }
}

extension Path.Component {

    /// A portable component made from arbitrary text, or `nil` when nothing nameable remains.
    ///
    /// The rules are the union of POSIX and Windows, on every platform, so a name made on one system
    /// opens on the others:
    /// - `/ \ : * ? " < > |`, control and format characters (including bidirectional overrides and
    ///   zero-width joiners), and line and paragraph separators become a space;
    /// - each run of white space becomes one space;
    /// - leading and trailing spaces and dots go (Windows drops them, and a leading dot hides a file);
    /// - a name whose part before the first dot is one of ``reserved`` gets `_` after that part,
    ///   so `con.txt` becomes `con_.txt`.
    ///
    /// The result is not bounded in length; see ``bounded(to:)``.
    public init?(cleaning text: Swift.String) {
        var replaced = ""
        for scalar in text.unicodeScalars {
            replaced.unicodeScalars.append(Self.isPortable(scalar) ? scalar : " ")
        }
        let words = replaced.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard
            let first = words.firstIndex(where: { !Self.isLoose($0) }),
            let last = words.lastIndex(where: { !Self.isLoose($0) })
        else {
            return nil
        }
        var name = Swift.String(words[first...last])
        let device = name.prefix { $0 != "." }
        if Self.reserved.contains(device.uppercased()) {
            name.insert("_", at: device.endIndex)
        }
        self.init(unchecked: name)
    }

    /// A portable component made from arbitrary text, or `fallback` when nothing nameable remains.
    ///
    /// Total: it never throws and never fails. The rules are those of ``init(cleaning:)``.
    public init(cleaning text: Swift.String, fallback: Path.Component) {
        self = Path.Component(cleaning: text) ?? fallback
    }
}

extension Path.Component {

    /// Whether a portable name can hold the scalar.
    private static func isPortable(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "/", "\\", ":", "*", "?", "\"", "<", ">", "|":
            return false

        default:
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                return false

            default:
                return true
            }
        }
    }

    /// Whether the character may not begin or end a portable name.
    private static func isLoose(_ character: Character) -> Bool {
        character == " " || character == "."
    }
}

extension Path.Component {

    /// What follows the last dot, or `nil` when there is no dot, the only dot leads (`.profile`), or
    /// nothing follows it.
    @inlinable
    public var `extension`: Path.Extension? {
        let text = string
        guard let dot = text.lastIndex(of: "."), dot != text.startIndex else {
            return nil
        }
        let afterDot = text.index(after: dot)
        guard afterDot != text.endIndex else {
            return nil
        }
        return Path.Extension(unchecked: Swift.String(text[afterDot...]))
    }

    /// The name without its ``extension``.
    @inlinable
    public var stem: Path.Stem {
        let text = string
        guard let dot = text.lastIndex(of: "."), dot != text.startIndex,
            text.index(after: dot) != text.endIndex
        else {
            return Path.Stem(unchecked: text)
        }
        return Path.Stem(unchecked: Swift.String(text[..<dot]))
    }
}

#if !os(Windows)

    extension Path.Component {

        /// The names Windows reserves for devices, in upper case.
        ///
        /// Windows refuses a file whose name, before its first dot, is one of these, compared
        /// case-insensitively: `con`, `CON.txt` and `Nul.tar.gz` all name a device. ``init(cleaning:)``
        /// applies the rule on every platform, so a name made on macOS or Linux still opens on
        /// Windows; there, swift-windows-32 declares the set on its own filename.
        public static let reserved: Set<Swift.String> = [
            "CON", "PRN", "AUX", "NUL",
            "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
            "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9",
        ]
    }

#endif

#if !os(Windows)
    extension Path.Component {

        @inlinable
        public init<Bytes: Swift.Sequence>(utf8 bytes: Bytes) throws(Path::Path.Component.Error)
        where Bytes.Element == UInt8 {

            var collected: [UInt8] = []
            for byte in bytes {

                if byte == 0x2F || byte == 0x00 {
                    throw .containsPathSeparator
                }
                collected.append(byte)
            }

            guard !collected.isEmpty else { throw .empty }

            guard let string = Swift.String.strict(utf8: collected) else {
                throw .invalidUTF8
            }

            try self.init(string)
        }

        @inlinable
        public init(utf8 buffer: UnsafeBufferPointer<UInt8>) throws(Path::Path.Component.Error) {
            guard !buffer.isEmpty else { throw .empty }

            if unsafe buffer.contains(where: { $0 == 0x2F || $0 == 0x00 }) {
                throw .containsPathSeparator
            }

            guard let string = unsafe Swift.String.strict(utf8: Array(buffer)) else {
                throw .invalidUTF8
            }

            try self.init(string)
        }
    }
#endif

extension Path.Component {

    /// This name with `number` after its stem, as Finder numbers a copy: `Report 2.pdf` for `Report.pdf`, `Report 2`
    /// for `Report`. Number 1, and any number below it, is the name itself.
    public func numbered(_ number: Cardinal) -> Path.Component {
        guard number > .one else { return self }
        let suffix = self.extension.map { "." + $0.string } ?? ""
        return Path.Component(unchecked: "\(stem.string) \(Int(clamping: number))\(suffix)")
    }

    @available(*, deprecated, message: "rewrite: numbered(Cardinal(UInt(clamping: $0)))")
    @_disfavoredOverload
    public func numbered<Number: BinaryInteger>(_ number: Number) -> Path.Component {
        numbered(Cardinal(UInt(clamping: number)))
    }
}
