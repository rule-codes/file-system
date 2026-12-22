public import Kernel

extension File.System.Parent.Check {

    public enum Error: Swift.Error, Equatable, Sendable {

        case accessDenied(path: File.Path)

        case notDirectory(path: File.Path)

        case missing(path: File.Path)

        case statFailed(path: File.Path, operation: Operation, code: Error::Error.Code)

        case invalidPath(path: File.Path)

        case networkPathNotFound(path: File.Path)

        case creationFailed(path: File.Path, underlying: File.System.Create.Directory.Error)
    }
}

extension File.System.Parent.Check.Error {

    public var isNotFound: Bool {
        if case .missing = self { return true }
        if case .creationFailed(_, let e) = self, e.isParentNotFound { return true }
        return false
    }

    public var isPermissionDenied: Bool {
        if case .accessDenied = self { return true }
        if case .creationFailed(_, let e) = self, e.isPermissionDenied { return true }
        return false
    }

    public var isNotDirectory: Bool {
        if case .notDirectory = self { return true }
        return false
    }

    public var isInvalidPath: Bool {
        if case .invalidPath = self { return true }
        return false
    }

    public var isNetworkPathNotFound: Bool {
        if case .networkPathNotFound = self { return true }
        return false
    }

    public var isCreationFailed: Bool {
        if case .creationFailed = self { return true }
        return false
    }
}

extension File.System.Parent.Check.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .accessDenied(let path):
            return Swift.String("Access denied to parent directory: ", followedBy: path)

        case .notDirectory(let path):
            return Swift.String("Path component is not a directory: ", followedBy: path)

        case .missing(let path):
            return Swift.String("Parent directory not found: ", followedBy: path)

        case .statFailed(let path, let operation, let code):
            return "\(operation.rawValue) failed for \(path): \(code)"

        case .invalidPath(let path):
            return Swift.String("Invalid path: ", followedBy: path)

        case .networkPathNotFound(let path):
            return Swift.String("Network path not found: ", followedBy: path)

        case .creationFailed(let path, let underlying):
            return "Failed to create parent directory \(path): \(underlying)"
        }
    }
}
