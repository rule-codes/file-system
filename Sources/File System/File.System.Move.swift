public import Kernel

extension File.System {

    public enum Move {}
}

extension File.System.Move {

    public static func move(
        from source: borrowing File.Path,
        to destination: borrowing File.Path,
        options: borrowing Options = .init()
    ) throws(Self.Error) {

        let overwrite = options.overwrite
        do throws(Kernel.File.Move.Error) {
            if overwrite {
                try Kernel.File.Move.move(from: source.view, to: destination.view)
            } else {
                try Kernel.File.Move.exclusive(from: source.view, to: destination.view)
            }
        } catch {

            if case .exists = error {
                throw .destinationExists(copy destination)
            }
            if case .crossDevice = error {
                try copyAndDelete(from: source, to: destination, options: options)
                return
            }
            throw .rename(error)
        }
    }

    internal static func copyAndDelete(
        from source: File.Path,
        to destination: File.Path,
        options: Options
    ) throws(Self.Error) {

        let isDirectory: Bool
        do throws(Kernel.File.Stats.Error) {
            isDirectory = try Kernel.File.Stats.lget(path: source.view).type == .directory
        } catch {
            isDirectory = false
        }

        if isDirectory {
            let directoryOptions = File.System.Copy.Options(
                overwrite: options.overwrite,
                copyAttributes: true,
                followSymlinks: false
            )
            do throws(File.System.Copy.Error) {
                try File.System.Copy.recursive(from: source, to: destination, options: directoryOptions)
            } catch {
                throw .copy(error)
            }
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: source, contents: true ? .deleted : .kept)
            } catch {
                throw .cleanup(cleanupError(error))
            }
            return
        }

        let copyOptions = File.System.Copy.Options(
            overwrite: options.overwrite,
            copyAttributes: true,
            followSymlinks: true
        )

        do throws(File.System.Copy.Error) {
            try File.System.Copy.copy(from: source, to: destination, options: copyOptions)
        } catch {
            throw .copy(error)
        }

        do throws(Kernel.File.Delete.Error) {
            try Kernel.File.Delete.delete(source.view)
        } catch {
            throw .cleanup(error)
        }
    }

    /// The `cleanup` error for a recursive delete that failed: an unlink error as it is, otherwise the nearest
    /// case, so the public error enum keeps its cases.
    private static func cleanupError(_ error: File.System.Delete.Error) -> Kernel.File.Delete.Error {
        if case .unlink(let unlink) = error { return unlink }
        if error.isNotFound { return .notFound }
        if error.isPermissionDenied { return .permission }
        return .platform(Error::Error(code: ._io))
    }

}

extension File.System.Move.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .destinationExists(let path):
            return "Destination already exists: \(path)"

        case .rename(let error):
            return "Rename failed: \(error)"

        case .copy(let error):
            return "Copy failed (cross-device): \(error)"

        case .cleanup(let error):
            return "Source cleanup failed after copy: \(error)"
        }
    }
}

extension File.System.Move {

    /// Moves `source` to `destination`, or, when that name is taken, to the first free name beside it, numbered as
    /// ``File/Path/Component/numbered(_:)`` gives: `Report 2.pdf`, then `Report 3.pdf`. Each try is an exclusive
    /// rename, so a file another process puts at one of those names in between is never replaced.
    ///
    /// - Returns: Where the file is now. A source that already has one of those names stays where it is.
    @discardableResult
    public static func free(from source: File.Path, to destination: File.Path) throws(Error) -> File.Path {
        guard let folder = destination.parent, let name = destination.components.last else {
            try move(from: source, to: destination)
            return destination
        }
        var number: Cardinal = .one
        while true {
            let candidate = folder / name.numbered(number)
            guard candidate != source else { return candidate }
            do throws(Error) {
                try move(from: source, to: candidate)
                return candidate
            } catch  where error.isDestinationExists {
                number = number + .one
            }
        }
    }
}
