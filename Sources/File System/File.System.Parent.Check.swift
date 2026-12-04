public import Kernel

extension File.System.Parent {

    public enum Check {}
}

extension File.System.Parent.Check {

    public static func verify(
        _ path: File.Path,
        intermediates: File.System.Intermediates
    ) throws(Self.Error) {
        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try Kernel.File.Stats.get(path: path.view)
        } catch {

            switch error {
            case .platform(let platformError):
                let code = platformError.code
                if code.isPermissionDenied {
                    throw .accessDenied(path: path)
                } else if code.isNotDirectory {
                    throw .notDirectory(path: path)
                } else if code.isNotFound {
                    if intermediates == .created {
                        try createParent(at: path)
                        return
                    }
                    throw .missing(path: path)
                } else if code.isInvalidPath {
                    throw .invalidPath(path: path)
                } else if code.isNetworkNotFound {
                    throw .networkPathNotFound(path: path)
                } else {
                    throw .statFailed(path: path, operation: .stat, code: code)
                }

            case .handle:
                throw .statFailed(path: path, operation: .stat, code: .posix(0))
            }
        }

        guard case .directory = stats.type else {
            throw .notDirectory(path: path)
        }
    }

    private static func createParent(at path: File.Path) throws(Self.Error) {
        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(
                at: path,
                intermediates: .created
            )
        } catch {
            throw .creationFailed(path: path, underlying: error)
        }
    }
}

extension File.System.Parent.Check {

    @available(*, deprecated, message: "rewrite: verify($0, intermediates: $1 ? .created : .required)")
    public static func verify(
        _ path: File.Path,
        createIntermediates: Bool
    ) throws(Self.Error) {
        try verify(path, intermediates: createIntermediates ? .created : .required)
    }
}
