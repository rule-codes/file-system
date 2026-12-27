public import Kernel

extension File.System.Link {

    public enum Symbolic {}
}

extension File.System.Link.Symbolic.Error {

    public var isAlreadyExists: Bool {
        switch self {
        case .symlink(let e): e == .exists
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .symlink(let e): e == .permission
        }
    }

    public var isParentNotFound: Bool {
        switch self {
        case .symlink(let e): e == .notFound || e == .notDirectory
        }
    }

    public var isReadOnly: Bool {
        switch self {
        case .symlink(let e): e == .readOnly
        }
    }
}

extension File.System.Link.Symbolic {

    public static func create(
        at path: borrowing File.Path,
        pointingTo target: borrowing File.Path
    ) throws(Self.Error) {
        do throws(Kernel.Link.Symbolic.Error) {
            try Kernel.Link.Symbolic.create(target: target.view, at: path.view)
        } catch {
            throw .symlink(error)
        }
    }
}

extension File.System.Link.Symbolic.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .symlink(let error):
            return "Symlink creation failed: \(error)"
        }
    }
}
