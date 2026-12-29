public import Kernel

extension File.System {

    public enum Delete {}
}

extension File.System.Delete {

    public static func delete(
        at path: borrowing File.Path,
        contents: Contents = .kept
    ) throws(Error) {

        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try lstat(path)
        } catch {
            throw .stat(error)
        }

        if case .link = stats.type {

            try unlink(at: path)
            return
        }

        let isDirectory = stats.type == .directory

        if isDirectory {
            if contents == .deleted {
                try deleteRecursive(at: path)
            } else {

                try rmdir(at: path)
            }
        } else {

            try unlink(at: path)
        }
    }

    @usableFromInline
    internal static func lstat(
        _ path: File.Path
    ) throws(Kernel.File.Stats.Error) -> Kernel.File.Stats {
        try Kernel.File.Stats.lget(path: path.view)
    }

    @usableFromInline
    internal static func unlink(at path: File.Path) throws(Error) {
        #if os(Windows)
            if Microsoft.Windows32.Kernel.File.isDirectory(path: path) { return try rmdir(at: path) }
        #endif
        do throws(Kernel.File.Delete.Error) {
            #if os(Windows)
                try settled { (error: Kernel.File.Delete.Error) in
                    guard case .permission = error else { return false }
                    return true
                } step: { () throws(Kernel.File.Delete.Error) in
                    do throws(Kernel.File.Delete.Error) {
                        try remove(path)
                    } catch {
                        guard case .permission = error, clearReadOnly(path) else { throw error }
                        try remove(path)
                    }
                }
            #else
                try remove(path)
            #endif
        } catch {
            throw .unlink(error)
        }
    }

    private static func remove(_ path: File.Path) throws(Kernel.File.Delete.Error) {
        try Kernel.File.Delete.delete(path.view)
    }

    #if os(Windows)
        private static func settled<Value, Failure: Swift.Error>(
            refused: (Failure) -> Bool,
            step: () throws(Failure) -> Value
        ) throws(Failure) -> Value {
            for milliseconds in [1, 2, 4, 8, 16, 32, 64] {
                do throws(Failure) {
                    return try step()
                } catch {
                    guard refused(error) else { throw error }
                    Kernel.Thread.sleep(.milliseconds(milliseconds))
                }
            }
            return try step()
        }

        private static func clearReadOnly(_ path: File.Path) -> Bool {
            do throws(Kernel.File.Attributes.Error) {
                try Kernel.File.Attributes.set(Kernel.File.Permissions(rawValue: 0o600), at: path.view)
                return true
            } catch {
                return false
            }
        }
    #endif

    @usableFromInline
    internal static func rmdir(at path: File.Path) throws(Error) {
        do throws(Kernel.Directory.Remove.Error) {
            #if os(Windows)
                try settled { (error: Kernel.Directory.Remove.Error) in
                    error == .permission
                } step: { () throws(Kernel.Directory.Remove.Error) in
                    try Kernel.Directory.Remove.remove(path.view)
                }
            #else
                try Kernel.Directory.Remove.remove(path.view)
            #endif
        } catch {
            throw .rmdir(error)
        }
    }

    #if os(Windows)
        @usableFromInline
        internal static func deleteRecursive(
            at path: File.Path
        ) throws(Error) {

            let stream: Kernel.Directory.Stream
            do throws(Kernel.Directory.Error) {
                stream = try settled { (error: Kernel.Directory.Error) in
                    error == .permission
                } step: { () throws(Kernel.Directory.Error) in
                    try Kernel.Directory.open(at: path.view)
                }
            } catch {
                throw .directory(error)
            }
            do {
                defer { stream.close() }

                while true {
                    let entry: Kernel.Directory.Entry?
                    do throws(Kernel.Directory.Error) {
                        entry = try stream.next()
                    } catch {
                        throw .directory(error)
                    }

                    guard let entry else {
                        break
                    }

                    if entry.isDotOrDotDot {
                        continue
                    }

                    let childPath = path / File.Name(from: entry).entryComponent

                    do throws(Error) {
                        if case .directory = entry.type {
                            try deleteRecursive(at: childPath)
                        } else {
                            try unlink(at: childPath)
                        }
                    } catch  where error.isNotFound {
                        continue
                    }
                }
            }

            try rmdir(at: path)
        }
    #else
        @usableFromInline
        internal static func deleteRecursive(
            at path: File.Path
        ) throws(Error) {
            try deleteRecursive(at: path) { entry in entry.type }
        }

        internal static func deleteRecursive(
            at path: File.Path,
            listed: (Kernel.Directory.Entry) -> Kernel.File.Stats.Kind?
        ) throws(Error) {
            let stream: Kernel.Directory.Stream
            do throws(Kernel.Directory.Error) {
                stream = try Kernel.Directory.Stream.unfollowed(at: path.view)
            } catch {
                throw .directory(error)
            }
            do {
                defer { stream.close() }
                try empty(stream, listed: listed)
            }

            try rmdir(at: path)
        }

        private static func empty(
            _ stream: Kernel.Directory.Stream,
            listed: (Kernel.Directory.Entry) -> Kernel.File.Stats.Kind?
        ) throws(Error) {
            while true {
                let entry: Kernel.Directory.Entry?
                do throws(Kernel.Directory.Error) {
                    entry = try stream.next()
                } catch {
                    throw .directory(error)
                }

                guard let entry else { return }

                if entry.isDotOrDotDot {
                    continue
                }

                do throws(Error) {
                    try remove(entry, in: stream, listed: listed)
                } catch  where error.isNotFound {
                    continue
                }
            }
        }

        private static func remove(
            _ entry: Kernel.Directory.Entry,
            in stream: Kernel.Directory.Stream,
            listed: (Kernel.Directory.Entry) -> Kernel.File.Stats.Kind?
        ) throws(Error) {
            var isDirectory: Bool
            if let type = listed(entry) {
                isDirectory = type == .directory
            } else {
                do throws(Kernel.Directory.Remove.Error) {
                    isDirectory = try stream.isDirectory(entry)
                } catch {
                    throw failure(error, directory: false)
                }
            }

            if isDirectory {
                var child: Kernel.Directory.Stream?
                do throws(Kernel.Directory.Error) {
                    child = try stream.open(entry)
                } catch {
                    guard error == .notDirectory else { throw .directory(error) }
                }
                if let child {
                    defer { child.close() }
                    try empty(child, listed: listed)
                }
                isDirectory = child != nil
            }

            do throws(Kernel.Directory.Remove.Error) {
                if isDirectory {
                    try stream.removeDirectory(entry)
                } else {
                    try stream.remove(entry)
                }
            } catch {
                throw failure(error, directory: isDirectory)
            }
        }

        private static func failure(_ error: Kernel.Directory.Remove.Error, directory: Bool) -> File.System.Delete.Error {
            if directory { return .rmdir(error) }
            switch error {
            case .notFound: return .unlink(.notFound)
            case .permission: return .unlink(.permission)
            case .notPermitted: return .unlink(.notPermitted)
            case .notDirectory: return .unlink(.notDirectory)
            case .busy: return .unlink(.busy)
            case .readOnly: return .unlink(.readOnly)
            case .loop: return .unlink(.loop)
            case .nameTooLong: return .unlink(.nameTooLong)
            case .notEmpty: return .rmdir(error)
            case .platform(let cause): return .unlink(.platform(cause))
            }
        }
    #endif
}
