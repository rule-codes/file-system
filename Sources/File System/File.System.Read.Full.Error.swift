public import Kernel
import Kernel_File

extension File.System.Read.Full {

    public enum Error: Swift.Error {

        case open(Kernel.File.Open.Error)

        case stat(Kernel.File.Stats.Error)

        case read(Kernel.IO.Read.Error)

        case isDirectory(File.Path)
    }
}

extension File.System.Read.Full.Error {

    public var isNotFound: Bool {
        switch self {
        case .open(let e):
            if case .path(.notFound) = e { return true }
            return false

        default:
            return false
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .open(let e):
            if case .platform(let p) = e, p.code.isPermissionDenied { return true }
            return false

        default:
            return false
        }
    }

    public var isDirectory: Bool {
        switch self {
        case .isDirectory:
            return true

        case .open(let e):
            if case .path(.isDirectory) = e { return true }
            return false

        default:
            return false
        }
    }

    public var isTooManyOpenFiles: Bool {
        switch self {
        case .open(let e):
            if case .handle(.limit) = e { return true }
            return false

        default:
            return false
        }
    }
}

extension File.System.Read.Full.Error: Swift.Equatable {}

#if !os(Windows)

    extension File.System.Read.Full.Error {

        public var code: Error::Error.Code {
            switch self {
            case .open(let error): error.code
            case .stat(.handle(let error)): error.code
            case .stat(.platform(let error)): error.code
            case .read(let error): error.code
            case .isDirectory: .EISDIR
            }
        }
    }

#endif

extension File.System.Read.Full.Error: Swift.Hashable {}
