public import Either
public import File_System
public import Path

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif os(Windows)
    import ucrt
    import WinSDK
#endif

extension File.Directory {

    public enum Temporary {}
}

extension File.Directory.Temporary {

    /// Why a temporary directory could not be found, named, listed or made.
    public enum Error: Swift.Error, Sendable {
        case location(Path::Path.Error)
        case name(File.Path.Component.Error)
        case listing(File.Directory.Contents.Error)
        case creation(File.System.Create.Directory.Error)
    }
}

extension File.Directory.Temporary {
    #if os(Windows)

        private static func getEnvironmentVariable(_ name: Swift.String) -> String? {
            name.withCString(encodedAs: UTF16.self) { wName in

                let requiredSize = GetEnvironmentVariableW(wName, nil, 0)
                guard requiredSize > 0 else { return nil }

                var buffer = [WCHAR](repeating: 0, count: Int(requiredSize))
                let written = GetEnvironmentVariableW(wName, &buffer, requiredSize)
                guard written > 0 && written < requiredSize else { return nil }

                return String(decodingCString: buffer, as: UTF16.self)
            }
        }
    #endif

    public static var system: File.Directory {
        get throws(Error) {
            let path: Swift.String
            #if os(Windows)
                path =
                    if let temp = getEnvironmentVariable("TEMP") {
                        temp
                    } else if let tmp = getEnvironmentVariable("TMP") {
                        tmp
                    } else {
                        "C:\\Temp"
                    }
            #else
                path =
                    if let ptr = unsafe getenv("TMPDIR") {
                        unsafe Swift.String(cString: ptr)
                    } else {
                        "/tmp"
                    }
            #endif
            do throws(Path::Path.Error) {
                return try File.Directory(validating: path)
            } catch {
                throw .location(error)
            }
        }
    }

    public static func cleanup(prefix: Swift.String = "test") throws(Error) {
        let base = try system
        let contents: [File.Directory.Entry]
        do throws(File.Directory.Contents.Error) {
            contents = try File.Directory.Contents.list(at: base)
        } catch {
            throw .listing(error)
        }
        let targetPrefix = "\(prefix)-"

        for entry in contents {
            guard let name = Swift.String(entry.name) else { continue }
            if name.hasPrefix(targetPrefix) {
                let component: File.Path.Component
                do throws(File.Path.Component.Error) {
                    component = try File.Path.Component(name)
                } catch {
                    continue
                }
                let path = base.path / component
                do throws(File.System.Delete.Error) {
                    try File.System.Delete.delete(at: path, contents: .deleted)
                } catch {}
            }
        }
    }

    internal static func randomID() -> Swift.String {
        Swift.String(Int.random(in: (0..<Int.max)), radix: 36)
    }

    /// A new, empty directory in ``system`` whose name begins with `prefix`.
    internal static func create(prefix: Swift.String) throws(Error) -> File.Path {
        let base = try system
        let name: File.Path.Component
        do throws(File.Path.Component.Error) {
            name = try File.Path.Component("\(prefix)-\(randomID())" as Swift.String)
        } catch {
            throw .name(error)
        }
        let path = base.path / name
        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(at: path)
        } catch {
            throw .creation(error)
        }
        return path
    }

    /// Deletes a directory made by ``create(prefix:)`` with everything in it; a failure is ignored.
    internal static func remove(_ path: File.Path) {
        do throws(File.System.Delete.Error) {
            try File.System.Delete.delete(at: path, contents: .deleted)
        } catch {}
    }
}

extension File.Directory.Temporary {

    public struct Scope: Sendable {

        public let prefix: Swift.String

        public init(prefix: Swift.String = "test") {
            self.prefix = prefix
        }
    }

}

extension File.Directory.Temporary.Scope {

    @discardableResult
    public func callAsFunction<T, E: Swift.Error>(
        _ body: (File.Directory) throws(E) -> T
    ) throws(Either<File.Directory.Temporary.Error, E>) -> T {
        let path: File.Path
        do throws(File.Directory.Temporary.Error) {
            path = try File.Directory.Temporary.create(prefix: prefix)
        } catch {
            throw .left(error)
        }
        defer { File.Directory.Temporary.remove(path) }
        do throws(E) {
            return try body(File.Directory(path))
        } catch {
            throw .right(error)
        }
    }

    @discardableResult
    public func callAsFunction<T, E: Swift.Error>(
        _ body: (File.Directory) async throws(E) -> T
    ) async throws(Either<File.Directory.Temporary.Error, E>) -> T {
        let path: File.Path
        do throws(File.Directory.Temporary.Error) {
            path = try File.Directory.Temporary.create(prefix: prefix)
        } catch {
            throw .left(error)
        }
        defer { File.Directory.Temporary.remove(path) }
        do throws(E) {
            return try await body(File.Directory(path))
        } catch {
            throw .right(error)
        }
    }
}

extension File.Directory {

    public static var temporary: Temporary.Scope {
        Temporary.Scope()
    }
}
