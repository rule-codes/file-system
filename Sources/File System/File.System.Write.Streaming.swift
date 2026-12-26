public import Kernel
import Kernel_File
public import String

extension File.System.Write {

    public enum Streaming {}
}

extension File.System.Write.Streaming {

    @inlinable
    public static func write<Chunks: Swift.Sequence>(
        _ chunks: Chunks,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) where Chunks.Element == [Byte] {
        try ensureParent(for: path, intermediates: intermediates)
        let context = try Self.open(path: copy path, options: options)
        try Self.finish(context, writing: chunks)
    }
}

extension File.System.Write.Streaming {

    @inlinable
    public static func write(
        _ bytes: [Byte],
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try ensureParent(for: path, intermediates: intermediates)
        let context = try Self.open(path: copy path, options: options)
        try Self.finish(context, writing: bytes.span)
    }

    @inlinable
    public static func write(
        _ bytes: ArraySlice<Byte>,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try ensureParent(for: path, intermediates: intermediates)

        var capturedError: Self.Error? = nil
        let resolved = copy path

        let wasContiguous = bytes.withContiguousStorageIfAvailable { buffer -> Bool in
            do throws(Error) {

                var contextStorage: Context? = nil
                contextStorage = try Self.open(path: resolved, options: options)
                guard let context = contextStorage.take() else {
                    preconditionFailure("open produced a context")
                }
                var succeeded = false
                defer {
                    if !succeeded {
                        Self.cleanup(context)
                    }
                }
                try unsafe Self.write(chunk: buffer.span, to: context)
                try Self.commit(context)
                succeeded = true
            } catch {
                capturedError = error
            }
            return true
        }

        if let error = capturedError {
            throw error
        }

        if wasContiguous != nil {
            return
        }

        try write(Array(bytes), to: path, options: options)
    }

    @inlinable
    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try ensureParent(for: path, intermediates: intermediates)
        let context = try Self.open(path: copy path, options: options)
        try Self.finish(context, writing: bytes)
    }
}

extension File.System.Write.Streaming {

    public static func write<E: Swift.Error>(
        to path: borrowing File.Path,
        using buffer: inout [Byte],
        intermediates: File.System.Intermediates = .required,
        options: Options = Options(),
        fill: (inout [Byte]) throws(E) -> Int
    ) throws(Error) {
        try ensureParent(for: path, intermediates: intermediates)
        let context = try Self.open(path: copy path, options: options)
        try Self.finish(context, using: &buffer, fill: fill)
    }
}

extension File.System.Write.Streaming {

    public static func open(
        path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options
    ) throws(Error) -> Context {
        try ensureParent(for: path, intermediates: intermediates)

        return try Self.open(path: copy path, options: options)
    }

}

extension File.System.Write.Streaming {
    @usableFromInline
    internal static func ensureParent(
        for path: borrowing File.Path,
        intermediates: File.System.Intermediates
    ) throws(Error) {
        guard intermediates == .created else { return }
        let parent = path.parentOrSelf
        do throws(File.System.Parent.Check.Error) {
            try File.System.Parent.Check.verify(parent, intermediates: .created)
        } catch {
            throw .parentVerificationFailed(
                path: parent,
                code: error.captured,
                message: "\(error)"
            )
        }
    }
}

extension File.System.Write.Streaming {

    public static func write<Chunks: Swift.Sequence>(
        _ chunks: Chunks,
        to path: borrowing Path::Path.Borrowed,
        options: Options = Options()
    ) throws(Error) where Chunks.Element == [Byte] {
        let context = try open(path: path, options: options)
        try finish(context, writing: chunks)
    }

    @inlinable
    public static func write(
        _ bytes: [Byte],
        to path: borrowing Path::Path.Borrowed,
        options: Options = Options()
    ) throws(Error) {
        let context = try open(path: path, options: options)
        try finish(context, writing: bytes.span)
    }

    @inlinable
    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing Path::Path.Borrowed,
        options: Options = Options()
    ) throws(Error) {
        let context = try open(path: path, options: options)
        try finish(context, writing: bytes)
    }
}

extension File.System.Write.Streaming {

    public static func write<E: Swift.Error>(
        to path: borrowing Path::Path.Borrowed,
        using buffer: inout [Byte],
        options: Options = Options(),
        fill: (inout [Byte]) throws(E) -> Int
    ) throws(Error) {
        let context = try open(path: path, options: options)
        try finish(context, using: &buffer, fill: fill)
    }
}

extension File.System.Write.Streaming {

    @inlinable
    internal static func finish<Chunks: Swift.Sequence>(
        _ context: borrowing Context,
        writing chunks: Chunks
    ) throws(Error) where Chunks.Element == [Byte] {
        do throws(Error) {
            for chunk in chunks {
                try write(chunk: chunk.span, to: context)
            }
            try commit(context)
        } catch {
            cleanup(context)
            throw error
        }
    }

    @usableFromInline
    internal static func finish(
        _ context: borrowing Context,
        writing bytes: borrowing Swift.Span<Byte>
    ) throws(Error) {
        do throws(Error) {
            try write(chunk: bytes, to: context)
            try commit(context)
        } catch {
            cleanup(context)
            throw error
        }
    }

    private static func finish<E: Swift.Error>(
        _ context: borrowing Context,
        using buffer: inout [Byte],
        fill: (inout [Byte]) throws(E) -> Int
    ) throws(Error) {
        var writeError: Self.Error? = nil

        defer {
            if writeError != nil {
                cleanup(context)
            }
        }

        while true {
            let bytesProduced: Int
            do throws(E) {
                bytesProduced = try fill(&buffer)
            } catch {
                let failure: Self.Error = .userError(
                    message: Swift.String(describing: error)
                )
                writeError = failure
                throw failure
            }

            if bytesProduced == 0 {
                break
            }

            guard bytesProduced <= buffer.count else {
                let failure: Self.Error = .invalidFillResult(
                    produced: bytesProduced,
                    capacity: buffer.count
                )
                writeError = failure
                throw failure
            }

            do throws(Error) {
                try write(chunk: buffer.span.extracting(0..<bytesProduced), to: context)
            } catch let error {
                writeError = error
                throw error
            }
        }

        do throws(Error) {
            try commit(context)
        } catch {
            writeError = error
            throw error
        }
    }
}

extension File.System.Write.Streaming {

    public static func open(
        path: borrowing Path::Path.Borrowed,
        options: Options
    ) throws(Error) -> Context {
        let pathString = Swift.String(path)
        let resolvedPath: File.Path
        do throws(File.Path.Error) {
            resolvedPath = try File.Path(pathString)
        } catch {
            throw .invalidPath(error)
        }
        return try open(path: resolvedPath, options: options)
    }

    @usableFromInline
    internal static func open(
        path resolvedPath: File.Path,
        options: Options
    ) throws(Error) -> Context {
        let (_, parent) = File.System.Write.resolvePaths(resolvedPath)

        if let code = File.System.Write.absence(of: parent) {
            throw .parentVerificationFailed(
                path: parent,
                code: code,
                message: "Parent directory does not exist"
            )
        }

        switch options.commit {
        case .atomic(let atomicOptions):
            let tempPath = try generateTempPath(
                in: parent,
                for: resolvedPath
            )
            let replaces = atomicOptions.strategy == .replaceExisting && File.System.Write.fileExists(resolvedPath)
            let fd = try createFile(
                at: tempPath,
                exclusive: true,
                permissions: replaces ? .ownerReadWrite : File.System.Metadata.Permissions.default.file.kernel
            )
            return Context(
                descriptor: fd,
                destination: .init(temporary: tempPath, resolved: resolvedPath, parent: parent),
                durability: atomicOptions.durability,
                isAtomic: true,
                strategy: atomicOptions.strategy
            )

        case .direct(let directOptions):
            if case .create = directOptions.strategy {
                if File.System.Write.fileExists(resolvedPath) {
                    throw .destinationExists(path: resolvedPath)
                }
            }
            let fd = try createFile(
                at: resolvedPath,
                exclusive: directOptions.strategy == .create,
                permissions: File.System.Metadata.Permissions.default.file.kernel
            )
            return Context(descriptor: fd, destination: .init(temporary: nil, resolved: resolvedPath, parent: parent), durability: directOptions.durability, isAtomic: false, strategy: nil)
        }
    }

    public static func write(
        chunk span: borrowing Swift.Span<Byte>,
        to context: borrowing Context
    ) throws(Error) {
        do throws(File.System.Write.Error) {
            try context.write(chunk: span)
        } catch { throw Self.Error(error) }
    }

    public static func commit(
        _ context: borrowing Context
    ) throws(Error) {
        do throws(File.System.Write.Error) {
            try context.sync()
        } catch { throw Self.Error(error) }

        if context.isAtomic, let tempPath = context.destination.temporary {
            switch context.strategy {
            case .replaceExisting, .none:
                try preservePermissions(of: context.destination.resolved, on: context.descriptor, tempPath: tempPath)
                do throws(File.System.Write.Error) {
                    try File.System.Write.atomicRename(
                        from: tempPath,
                        to: context.destination.resolved
                    )
                } catch { throw Self.Error(error) }

            case .noClobber:
                do throws(File.System.Write.Error) {
                    try File.System.Write.atomicRenameNoClobber(
                        from: tempPath,
                        to: context.destination.resolved
                    )
                } catch { throw Self.Error(error) }
            }

            if context.durability == .full {
                do throws(File.System.Write.Error) {
                    try File.System.Write.syncDirectory(context.destination.parent)
                } catch {
                    if case .directory(let path, let code, let msg) = error {
                        throw Self.Error.directorySyncFailedAfterCommit(
                            path: path,
                            code: code,
                            message: msg
                        )
                    }
                    throw Self.Error(error)
                }
            }
        }
    }

    private static func preservePermissions(
        of destination: File.Path,
        on descriptor: borrowing Kernel.Descriptor,
        tempPath: File.Path
    ) throws(Error) {
        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try Kernel.File.Stats.lget(path: destination.view)
        } catch {
            return
        }
        do throws(Kernel.File.Attributes.Error) {
            try Kernel.File.Attributes.set(stats.permissions, on: descriptor)
        } catch {
            let code = Error::Error.Code.captured()
            throw .fileCreationFailed(
                path: tempPath,
                code: code,
                message: "fchmod to the replaced file's permissions failed: \(error)"
            )
        }
    }

    public static func cleanup(_ context: borrowing Context) {
        if let tempPath = context.destination.temporary {
            do throws(Kernel.File.Delete.Error) {
                try Kernel.File.Delete.delete(tempPath.view)
            } catch {

            }
        }
    }
}

extension File.System.Write.Streaming {
    private static func createFile(
        at path: File.Path,
        exclusive: Bool,
        permissions: Kernel.File.Permissions
    ) throws(Error) -> Kernel.Descriptor {
        var options: Kernel.File.Open.Options = [.create, .execClose]
        if exclusive {
            options.insert(.exclusive)
        } else {
            options.insert(.truncate)
        }

        do throws(Kernel.File.Open.Error) {

            var descriptor: Kernel.Descriptor = .invalid
            descriptor = try Kernel.File.Open.open(path: path.view, mode: .write, permissions: permissions, options: options)
            return descriptor
        } catch {
            throw .fileCreationFailed(
                path: path,
                code: .captured(),
                message: "open failed: \(error)"
            )
        }
    }

    private static func generateTempPath(
        in parent: File.Path,
        for dest: File.Path
    ) throws(Error) -> File.Path {
        guard let baseName = dest.lastComponent else {
            throw .fileCreationFailed(
                path: dest,
                code: .invalid,
                message: "destination has no filename component"
            )
        }
        let tempComponent: File.Path.Component
        do throws(File.System.Write.Error) {
            tempComponent = try File.System.Write.component(".", baseName, ".streaming.", random: 12, ".tmp")
        } catch { throw Self.Error(error) }
        return parent.appending(tempComponent)
    }
}
