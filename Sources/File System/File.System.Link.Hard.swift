public import Kernel

extension File.System.Link {

    public enum Hard {}
}

extension File.System.Link.Hard.Error {

    public var isSourceNotFound: Bool {
        switch self {
        case .link(let e): e == .notFound
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .link(let e): e == .permission
        }
    }

    public var isAlreadyExists: Bool {
        switch self {
        case .link(let e): e == .exists
        }
    }

    public var isCrossDevice: Bool {
        switch self {
        case .link(let e): e == .crossDevice
        }
    }

    public var isDirectory: Bool {
        switch self {
        case .link(let e): e == .isDirectory
        }
    }
}

extension File.System.Link.Hard {

    public static func create(
        at path: borrowing File.Path,
        to existing: borrowing File.Path
    ) throws(Self.Error) {
        do throws(Kernel.Link.Error) {
            try Kernel.Link.create(at: path.view, to: existing.view)
        } catch {
            throw .link(error)
        }
    }
}

extension File.System.Link.Hard.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .link(let error):
            return "Hard link creation failed: \(error)"
        }
    }
}
