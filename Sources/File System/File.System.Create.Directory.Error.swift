public import Kernel

extension File.System.Create.Directory {

    public enum Error: Swift.Error, Equatable, Sendable {

        case mkdir(Kernel.Directory.Create.Error)
    }
}

extension File.System.Create.Directory.Error {

    public var isAlreadyExists: Bool {
        switch self {
        case .mkdir(let e): e == .exists
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .mkdir(let e): e == .permission
        }
    }

    public var isParentNotFound: Bool {
        switch self {
        case .mkdir(let e): e == .notFound || e == .notDirectory
        }
    }

    public var isReadOnly: Bool {
        switch self {
        case .mkdir(let e): e == .readOnly
        }
    }

    public var isNoSpace: Bool {
        switch self {
        case .mkdir(let e): e == .noSpace
        }
    }
}

extension File.System.Create.Directory.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .mkdir(let error):
            return "Directory creation failed: \(error)"
        }
    }
}

#if !os(Windows)

    extension File.System.Create.Directory.Error {

        public var code: Error::Error.Code {
            switch self {
            case .mkdir(.notFound): .ENOENT
            case .mkdir(.permission): .EACCES
            case .mkdir(.exists): .EEXIST
            case .mkdir(.notDirectory): .ENOTDIR
            case .mkdir(.readOnly): .EROFS
            case .mkdir(.noSpace): .ENOSPC
            case .mkdir(.loop): .ELOOP
            case .mkdir(.nameTooLong): .ENAMETOOLONG
            case .mkdir(.platform(let error)): error.code
            }
        }
    }

#endif
