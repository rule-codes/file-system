public import Either
public import File_System

extension File {

    public struct Temporary: Sendable {

        public let ext: Swift.String

        public let prefix: Swift.String

        internal init(extension ext: Swift.String, prefix: Swift.String) {
            self.ext = ext
            self.prefix = prefix
        }
    }

    public static func temporary(
        extension ext: Swift.String,
        prefix: Swift.String = "test"
    ) -> Temporary {
        Temporary(extension: ext, prefix: prefix)
    }
}

extension File.Temporary {

    /// The path of a new file in a new temporary directory.
    private func path() throws(File.Directory.Temporary.Error) -> (directory: File.Path, file: File.Path) {
        let directory = try File.Directory.Temporary.create(prefix: prefix)
        do throws(File.Path.Component.Error) {
            let name = try File.Path.Component(
                "\(prefix)-\(File.Directory.Temporary.randomID()).\(ext)" as Swift.String
            )
            return (directory, directory / name)
        } catch {
            File.Directory.Temporary.remove(directory)
            throw .name(error)
        }
    }

    @discardableResult
    public func callAsFunction<T, E: Swift.Error>(
        _ body: (File.Path) throws(E) -> T
    ) throws(Either<File.Directory.Temporary.Error, E>) -> T {
        let paths: (directory: File.Path, file: File.Path)
        do throws(File.Directory.Temporary.Error) {
            paths = try path()
        } catch {
            throw .left(error)
        }
        defer { File.Directory.Temporary.remove(paths.directory) }
        do throws(E) {
            return try body(paths.file)
        } catch {
            throw .right(error)
        }
    }

    @discardableResult
    public func callAsFunction<T, E: Swift.Error>(
        _ body: (File.Path) async throws(E) -> T
    ) async throws(Either<File.Directory.Temporary.Error, E>) -> T {
        let paths: (directory: File.Path, file: File.Path)
        do throws(File.Directory.Temporary.Error) {
            paths = try path()
        } catch {
            throw .left(error)
        }
        defer { File.Directory.Temporary.remove(paths.directory) }
        do throws(E) {
            return try await body(paths.file)
        } catch {
            throw .right(error)
        }
    }
}
