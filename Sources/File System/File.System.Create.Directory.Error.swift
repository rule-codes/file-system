public import Kernel

extension File.System.Create.Directory {

    public enum Error: Swift.Error, Equatable {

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
        case .mkdir(let e): e.isRefused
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
            case .mkdir(let e): e.code
            }
        }
    }

#endif

extension File.System.Create.Directory.Error: Swift.Hashable {}
