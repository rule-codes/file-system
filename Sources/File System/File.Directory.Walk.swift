import Either
import Kernel

extension File.Directory {

    public struct Walk: Sendable {

        public let path: File.Path

        @usableFromInline
        internal init(_ path: File.Path) {
            self.path = path
        }
    }
}

extension File.Directory {

    public var walk: Walk {
        Walk(path)
    }
}

extension File.Directory.Walk {

    public func callAsFunction(
        options: borrowing Options = Options()
    ) throws(File.Directory.Walk.Error) -> [File.Directory.Entry] {
        var entries: [File.Directory.Entry] = []
        do throws(Either<File.Directory.Walk.Error, Never>) {
            try iterate(options: options) { entry in
                entries.append(entry)
                return .continue
            }
        } catch {

            throw error.value
        }
        return entries
    }
}

extension File.Directory.Walk {

    public func iterate<E: Swift.Error>(
        options: borrowing Options = Options(),
        body: (File.Directory.Entry) throws(E) -> File.Directory.Walk.Control
    ) throws(Either<File.Directory.Walk.Error, E>) {
        var bodyError: E?
        var visited: Set<Identity> = []
        var stopped = false
        do throws(File.Directory.Walk.Error) {
            try Self.walkCallback(
                at: File.Directory(path),
                depth: .zero,
                visited: &visited,
                stopped: &stopped,
                options: options,
                body: { entry in
                    do throws(E) {
                        return try body(entry)
                    } catch {
                        bodyError = error
                        return .break
                    }
                }
            )
        } catch {
            throw .left(error)
        }
        if let error = bodyError {
            throw .right(error)
        }
    }

    public func files(
        options: borrowing Options = Options(),
        body: (File) -> File.Directory.Walk.Control
    ) throws(File.Directory.Walk.Error) {
        do throws(Either<File.Directory.Walk.Error, Never>) {
            try iterate(options: options) { entry in
                guard entry.type == .file, let path = entry.validPath else {
                    return .continue
                }
                return body(File(path))
            }
        } catch {

            throw error.value
        }
    }

    public func directories(
        options: borrowing Options = Options(),
        body: (File.Directory) -> File.Directory.Walk.Control
    ) throws(File.Directory.Walk.Error) {
        do throws(Either<File.Directory.Walk.Error, Never>) {
            try iterate(options: options) { entry in
                guard entry.type == .directory, let path = entry.validPath else {
                    return .continue
                }
                return body(File.Directory(path))
            }
        } catch {

            throw error.value
        }
    }
}

extension File.Directory.Walk {
    @usableFromInline
    internal static func walkCallback(
        at directory: File.Directory,
        depth: Cardinal,
        visited: inout Set<Identity>,
        stopped: inout Bool,
        options: Options,
        body: (File.Directory.Entry) -> File.Directory.Walk.Control
    ) throws(File.Directory.Walk.Error) {

        if stopped {
            return
        }

        if let limit = options.depth, depth > limit {
            return
        }

        if options.followSymlinks {
            if let key = identity(at: directory.path) {
                let (inserted, _) = visited.insert(key)
                if !inserted {
                    return
                }
            }
        }

        var walkError: File.Directory.Walk.Error?

        do throws(Either<File.Directory.Contents.Error, Never>) {
            try File.Directory.Contents.iterate(at: directory) { entry in

                if !options.includeHidden && entry.name.isHiddenByDotPrefix {
                    return .continue
                }

                if let entryPath = entry.validPath {

                    switch body(entry) {
                    case .continue:
                        break

                    case .skip:
                        return .continue

                    case .break:
                        stopped = true
                        return .break
                    }

                    if entry.type == .directory {
                        let subdir = File.Directory(entryPath)
                        do throws(File.Directory.Walk.Error) {
                            try walkCallback(
                                at: subdir,
                                depth: depth.add.saturating(.one),
                                visited: &visited,
                                stopped: &stopped,
                                options: options,
                                body: body
                            )
                        } catch {
                            walkError = error
                            return .break
                        }
                        if stopped {
                            return .break
                        }
                    } else if entry.type == .symbolicLink && options.followSymlinks {
                        let info: File.System.Metadata.Info?
                        do throws(Kernel.File.Stats.Error) {
                            info = try File.System.Stat.info(at: entryPath)
                        } catch {
                            info = nil
                        }
                        if let info,
                            info.type == .directory
                        {
                            let subdir = File.Directory(entryPath)
                            do throws(File.Directory.Walk.Error) {
                                try walkCallback(
                                    at: subdir,
                                    depth: depth.add.saturating(.one),
                                    visited: &visited,
                                    stopped: &stopped,
                                    options: options,
                                    body: body
                                )
                            } catch {
                                walkError = error
                                return .break
                            }
                            if stopped {
                                return .break
                            }
                        }
                    }
                } else {

                    let context = Undecodable.Context(
                        parent: entry.parent,
                        name: entry.name,
                        type: entry.type,
                        depth: depth
                    )
                    switch options.onUndecodable(context) {
                    case .skip:
                        break

                    case .emit:
                        switch body(entry) {
                        case .continue, .skip:
                            break

                        case .break:
                            stopped = true
                            return .break
                        }

                    case .stopAndThrow:
                        walkError = .undecodableEntry(parent: entry.parent, name: entry.name)
                        return .break
                    }
                }

                return .continue
            }
        } catch {

            switch error.value {
            case .pathNotFound(let p):
                throw .pathNotFound(p)

            case .permissionDenied(let p):
                throw .permissionDenied(p)

            case .notADirectory(let p):
                throw .notADirectory(p)

            case .readFailed(let errno, let message):
                throw .walkFailed(errno: errno, message: message)
            }
        }

        if let error = walkError {
            throw error
        }
    }

}

extension File.Directory.Walk {

    @usableFromInline
    internal static func identity(at path: File.Path) -> Identity? {
        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try File.System.Stat.info(at: path)
        } catch {
            return nil
        }
        return Identity(device: info.device, inode: info.inode)
    }
}

extension File.Directory.Walk: Swift.Equatable {}
extension File.Directory.Walk: Swift.Hashable {}
