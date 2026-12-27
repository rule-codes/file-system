public import Kernel
import Kernel_File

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
                attributes: true,
                followSymlinks: false
            )
            do throws(File.System.Copy.Error) {
                try File.System.Copy.recursive(from: source, to: destination, options: directoryOptions)
            } catch {
                throw .copy(error)
            }
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: source, contents: .deleted)
            } catch {
                throw .cleanup(cleanupError(error))
            }
            return
        }

        let copyOptions = File.System.Copy.Options(
            overwrite: options.overwrite,
            attributes: true,
            followSymlinks: false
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

    internal static func cleanupError(_ error: File.System.Delete.Error) -> Kernel.File.Delete.Error {
        if case .unlink(let unlink) = error { return unlink }
        if error.isNotFound { return .notFound }
        if error.isPermissionDenied { return .permission }
        return .platform(Error::Error(code: .io))
    }

}

extension File.System.Move.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .destinationExists(let path):
            return Swift.String("Destination already exists: ", followedBy: path)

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

    @discardableResult
    public static func free(from source: File.Path, to destination: File.Path) throws(Error) -> File.Path {
        guard let name = destination.lastComponent else { throw .destinationExists(destination) }
        var candidate = destination
        var number: Cardinal = .one
        while true {
            guard candidate != source else { return candidate }
            do throws(Error) {
                try move(from: source, to: candidate)
                return candidate
            } catch  where error.isDestinationExists {
                number = number.add.saturating(.one)
                let numbered = name.numbered(number)
                candidate = destination.parent.map { $0 / numbered } ?? File.Path(copying: numbered.view)
            }
        }
    }
}
