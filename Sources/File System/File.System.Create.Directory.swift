import Kernel

extension File.System.Create {

    public enum Directory {}
}

extension File.System.Create.Directory {

    public static func create(
        at path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = .init()
    ) throws(Self.Error) {
        let permissions = (options.permissions ?? File.System.Metadata.Permissions.default.directory).kernel

        if intermediates == .created {
            try Self.createIntermediates(at: path, permissions: permissions)
        } else {
            try mkdir(at: path, permissions: permissions)
        }
    }

    private static func mkdir(
        at path: File.Path,
        permissions: Kernel.File.Permissions
    ) throws(Self.Error) {
        do throws(Kernel.Directory.Create.Error) {
            try Kernel.Directory.Create.create(path.view, permissions: permissions)
        } catch {
            throw .mkdir(error)
        }
    }

    private static func createIntermediates(
        at path: File.Path,
        permissions: Kernel.File.Permissions
    ) throws(Self.Error) {

        let existsAsDirectory: Bool
        do throws(Kernel.File.Stats.Error) {
            let stats = try Kernel.File.Stats.get(path: path.view)
            existsAsDirectory = stats.type == .directory
        } catch {

            existsAsDirectory = false
        }

        if existsAsDirectory {
            return
        }

        if let parentPath = path.parent {
            try createIntermediates(at: parentPath, permissions: permissions)
        }

        do throws(Kernel.Directory.Create.Error) {
            try Kernel.Directory.Create.create(path.view, permissions: permissions)
        } catch {

            if case .exists = error {
                let isDir: Bool
                do throws(Kernel.File.Stats.Error) {
                    let stats = try Kernel.File.Stats.get(path: path.view)
                    isDir = stats.type == .directory
                } catch {
                    isDir = false
                }
                if isDir {
                    return
                }
            }
            throw .mkdir(error)
        }
    }
}

extension File.System.Create.Directory {

    @available(*, deprecated, message: "rewrite: create(at: $0, intermediates: $1 ? .created : .required)")
    public static func create(
        at path: borrowing File.Path,
        createIntermediates: Bool
    ) throws(Self.Error) {
        try create(at: path, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: create(at: $0, intermediates: $2 ? .created : .required, options: $1)"
    )
    public static func create(
        at path: borrowing File.Path,
        options: Options,
        createIntermediates: Bool
    ) throws(Self.Error) {
        try create(at: path, intermediates: createIntermediates ? .created : .required, options: options)
    }
}
