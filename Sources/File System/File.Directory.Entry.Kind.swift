import Binary
import Kernel

extension File.Directory.Entry {

    public enum Kind: Sendable {

        case file

        case directory

        case symbolicLink

        case other
    }
}

extension File.Directory.Entry.Kind: RawRepresentable {
    public var rawValue: Byte {
        switch self {
        case .file: return Byte(bitPattern: 0)
        case .directory: return Byte(bitPattern: 1)
        case .symbolicLink: return Byte(bitPattern: 2)
        case .other: return Byte(bitPattern: 3)
        }
    }

    public init?(rawValue: Byte) {
        switch rawValue.bitPattern {
        case 0: self = .file
        case 1: self = .directory
        case 2: self = .symbolicLink
        case 3: self = .other
        default: return nil
        }
    }
}

extension File.Directory.Entry.Kind: Binary.Serializable {
    @inlinable
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ value: Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        buffer.append(value.rawValue)
    }
}

extension File.Directory.Entry.Kind {

    internal init(lstat path: File.Path) {
        do throws(Kernel.File.Stats.Error) {
            let stats = try Kernel.File.Stats.lget(path: path.view)
            switch stats.type {
            case .regular:
                self = .file

            case .directory:
                self = .directory

            case .link(.symbolic), .link:
                self = .symbolicLink

            default:
                self = .other
            }
        } catch {
            self = .other
        }
    }
}
