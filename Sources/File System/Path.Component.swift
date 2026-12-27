public import ISO_9899_String
public import Kernel
public import Path

extension Path.Component {

    public static let limit: Int = 255

    public func bounded(to bytes: Cardinal = Cardinal(UInt(Path.Component.limit))) -> Path.Component? {
        let bytes = Int(clamping: bytes)
        let text = string
        guard text.utf8.count > bytes else {
            return self
        }
        var kept = text.utf8.prefix(max(0, bytes))
        while kept.endIndex.samePosition(in: text) == nil { _ = kept.popLast() }
        return kept.isEmpty ? nil : Path.Component(keeping: Swift.String(Substring(kept)))
    }
}

extension Path.Component {

    internal init(keeping text: Swift.String) {
        #if os(Windows)
            let units = Swift.Array(text.utf16)
            self.init(unchecked: units.span)
        #else
            self.init(unchecked: text.utf8.span)
        #endif
    }
}

extension Path.Component {

    public init?(cleaning text: Swift.String) {
        var replaced = ""
        for scalar in text.unicodeScalars {
            let portable: Bool
            switch scalar {
            case "/", "\\", ":", "*", "?", "\"", "<", ">", "|":
                portable = false

            default:
                switch scalar.properties.generalCategory {
                case .control, .format, .lineSeparator, .paragraphSeparator:
                    portable = false

                default:
                    portable = true
                }
            }
            replaced.unicodeScalars.append(portable ? scalar : " ")
        }
        var words = ""
        var spaced = false
        for character in replaced {
            if character.isWhitespace {
                spaced = !words.isEmpty
                continue
            }
            if spaced {
                words.append(" ")
                spaced = false
            }
            words.append(character)
        }
        var kept = words.drop(while: Self.isLoose)
        while let last = kept.last, Self.isLoose(last) { _ = kept.popLast() }
        guard !kept.isEmpty else {
            return nil
        }
        let device = kept.prefix { $0 != "." }
        let name = Self.reserved.contains(device.uppercased()) ? device + "_" + kept.drop { $0 != "." } : kept
        self.init(unchecked: Swift.String(name))
    }

    public init(cleaning text: Swift.String, fallback: Path.Component) {
        self = Path.Component(cleaning: text) ?? fallback
    }
}

extension Path.Component {

    private static func isLoose(_ character: Character) -> Bool {
        character == " " || character == "."
    }
}

extension Path.Component {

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

            var inline = InlineArray<256, UInt8>(repeating: 0)
            var spilled: [UInt8] = []
            var count = 0
            for byte in bytes {

                if byte == 0x2F || byte == 0x00 {
                    throw .containsPathSeparator
                }
                if count < inline.count {
                    inline[count] = byte
                } else {
                    if spilled.isEmpty {
                        spilled.reserveCapacity(inline.count + 1)
                        for index in inline.indices { spilled.append(inline[index]) }
                    }
                    spilled.append(byte)
                }
                count += 1
            }

            guard count > 0 else { throw .empty }

            let units = inline.span
            if count <= units.count {
                try self.init(checking: units.extracting(0..<count))
            } else {
                try self.init(checking: spilled.span)
            }
        }

        @usableFromInline
        internal init(checking units: Swift.Span<UInt8>) throws(Path::Path.Component.Error) {
            do {
                _ = try UTF8Span(validating: units)
            } catch {
                throw .invalidUTF8
            }
            for index in units.indices where units[index] < 0x20 || units[index] == 0x7F {
                throw .containsControlCharacters
            }
            self.init(unchecked: units)
        }
    }
#endif

extension Path.Component {

    public func numbered(_ number: Cardinal) -> Path.Component {
        guard number > .one else { return self }
        let suffix = self.extension.map { "." + $0.string } ?? ""
        return Path.Component(keeping: "\(stem.string) \(Int(clamping: number))\(suffix)")
    }
}
