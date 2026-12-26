public import Kernel
import Kernel_File
public import String

extension File.System.Write.Atomic.Error {

    init(_ error: File.System.Write.Error) {
        switch error {
        case .sync(let code, let msg):
            self = .syncFailed(code: code, message: msg)

        case .close(let code, let msg):
            self = .closeFailed(code: code, message: msg)

        case .rename(let from, let to, let code, let msg):
            self = .renameFailed(from: from, to: to, code: code, message: msg)

        case .exists(let path):
            self = .destinationExists(path: path)

        case .directory(let path, let code, let msg):
            self = .directorySyncFailed(path: path, code: code, message: msg)

        case .write(let written, let expected, let code, let msg):
            self = .writeFailed(
                bytesWritten: written,
                bytesExpected: expected,
                code: code,
                message: msg
            )

        case .random(let code, let msg):
            self = .randomGenerationFailed(
                code: code,
                operation: "getrandom",
                message: msg
            )
        }
    }
}

extension File.System.Write.Atomic {

    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing Path::Path.Borrowed,
        options: borrowing Options = Options()
    ) throws(Error) {
        let pathString = Swift.String(path)
        let resolved: File.Path
        do throws(File.Path.Error) {
            resolved = try File.Path(pathString)
        } catch {
            throw .invalidPath(error)
        }
        try write(bytes, toPath: resolved, options: options)
    }

    internal static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        toPath resolved: File.Path,
        options: borrowing Options
    ) throws(Error) {
        typealias Phase = File.System.Write.Atomic.Commit.Phase

        var phase: Phase = .pending

        let (_, parent) = File.System.Write.resolvePaths(resolved)

        if let code = File.System.Write.absence(of: parent) {
            throw .parentVerificationFailed(
                path: parent,
                code: code,
                message: "Parent directory does not exist"
            )
        }

        let destStats = statIfExists(resolved)

        let permissions: Kernel.File.Permissions =
            if options.preservation.contains(.permissions), File.System.Write.permissionsHolder(resolved) != nil {
                .ownerReadWrite
            } else if let stated = options.permissions {
                stated.kernel
            } else {
                File.System.Metadata.Permissions.default.file.kernel
            }

        var tempFile = try createTempFileWithRetry(
            in: parent,
            for: resolved,
            permissions: permissions
        )
        let tempPath = tempFile.path
        guard let descriptor = tempFile.descriptor.take() else {
            preconditionFailure("a created temporary file holds its descriptor")
        }
        phase = .writing

        defer {

            if phase < .renamedPublished {
                do throws(Kernel.File.Delete.Error) {
                    try Kernel.File.Delete.delete(tempPath.view)
                } catch {

                }
            }
        }

        do throws(File.System.Write.Error) {
            try File.System.Write.writeAll(bytes, to: descriptor)
        } catch { throw Self.Error(error) }

        do throws(File.System.Write.Error) {
            try File.System.Write.syncFile(
                descriptor,
                durability: options.durability
            )
        } catch { throw Self.Error(error) }
        phase = .syncedFile

        if let stats = destStats {
            try applyAttributes(
                from: resolved,
                to: tempPath,
                options: options
            )
            try applyMetadata(
                from: stats,
                to: descriptor,
                options: options
            )
        }

        do throws(File.System.Write.Error) {
            try File.System.Write.closeFile(descriptor)
        } catch { throw Self.Error(error) }
        phase = .closed

        switch options.strategy {
        case .replaceExisting:
            do throws(File.System.Write.Error) {
                try File.System.Write.atomicRename(
                    from: tempFile.path,
                    to: resolved
                )
            } catch { throw Self.Error(error) }

        case .noClobber:
            do throws(File.System.Write.Error) {
                try File.System.Write.atomicRenameNoClobber(
                    from: tempFile.path,
                    to: resolved
                )
            } catch { throw Self.Error(error) }
        }
        phase = .renamedPublished

        if options.durability == .full {
            phase = .directorySyncAttempted
            do throws(File.System.Write.Error) {
                try File.System.Write.syncDirectory(parent)
                phase = .syncedDirectory
            } catch {
                if case .directory(let path, let code, let msg) = error {
                    throw .directorySyncFailedAfterCommit(
                        path: path,
                        code: code,
                        message: msg
                    )
                }
                throw Self.Error(error)
            }
        } else {
            phase = .syncedDirectory
        }
    }
}

extension File.System.Write.Atomic {
    private static func statIfExists(
        _ path: File.Path
    ) -> Kernel.File.Stats? {
        do throws(Kernel.File.Stats.Error) {
            return try Kernel.File.Stats.lget(path: path.view)
        } catch {
            return nil
        }
    }
}

extension File.System.Write.Atomic {

    private struct TempFile: ~Copyable, Sendable {
        var descriptor: Kernel.Descriptor?
        let path: File.Path
    }

    private static let maxTempFileAttempts = 64

    private static func createTempFileWithRetry(
        in parent: File.Path,
        for dest: File.Path,
        permissions: Kernel.File.Permissions
    ) throws(Error) -> TempFile {
        guard let baseName = dest.lastComponent else {
            throw .tempFileCreationFailed(
                directory: parent,
                code: .invalid,
                message: "destination has no filename component"
            )
        }
        let pid = Kernel.Process.ID.current

        for attempt in 0..<maxTempFileAttempts {
            let tempComponent: File.Path.Component
            do throws(File.System.Write.Error) {
                tempComponent = try File.System.Write.component(
                    ".",
                    baseName,
                    ".atomic.",
                    "\(pid).",
                    random: 12,
                    ".tmp"
                )
            } catch { throw Self.Error(error) }
            let tempPath = parent.appending(tempComponent)

            do throws(Kernel.File.Open.Error) {

                var fd: Kernel.Descriptor = .invalid
                fd = try Kernel.File.Open.open(path: tempPath.view, mode: .readWrite, permissions: permissions, options: [.create, .exclusive])
                return TempFile(descriptor: fd, path: tempPath)
            } catch {
                let code = Error::Error.Code.captured()
                if case .path(.exists) = error,
                    attempt < maxTempFileAttempts - 1
                {
                    continue
                }
                throw .tempFileCreationFailed(
                    directory: parent,
                    code: code,
                    message: "\(error)"
                )
            }
        }

        throw .tempFileCreationFailed(
            directory: parent,

            code: .exists,
            message: "Failed after \(maxTempFileAttempts) attempts"
        )
    }
}

extension File.System.Write.Atomic {
    private static func applyMetadata(
        from stats: Kernel.File.Stats,
        to descriptor: borrowing Kernel.Descriptor,
        options: borrowing Options
    ) throws(Error) {
        var isLink = false
        if case .link = stats.type { isLink = true }
        if options.preservation.contains(.permissions), !isLink {
            do throws(Kernel.File.Attributes.Error) {
                try Kernel.File.Attributes.set(
                    stats.permissions,
                    on: descriptor
                )
            } catch {
                let code = Error::Error.Code.captured()
                throw .metadataPreservationFailed(
                    operation: "fchmod",
                    code: code,
                    message: "\(error)"
                )
            }
        }

        if case .preserve(let strict) = options.ownership {
            do throws(Kernel.File.Chown.Error) {
                try Kernel.File.Chown.fchown(
                    descriptor,
                    uid: stats.uid,
                    gid: stats.gid
                )
            } catch {
                let code = Error::Error.Code.captured()
                if strict {
                    throw .metadataPreservationFailed(
                        operation: "fchown",
                        code: code,
                        message: "\(error)"
                    )
                }
            }
        }

        if options.preservation.contains(.timestamps) {
            do throws(Kernel.File.Times.Error) {
                try Kernel.File.Times.set(
                    access: stats.accessTime,
                    modification: stats.modificationTime,
                    on: descriptor
                )
            } catch {
                let code = Error::Error.Code.captured()
                throw .metadataPreservationFailed(
                    operation: "futimens",
                    code: code,
                    message: "\(error)"
                )
            }
        }
    }

    private static func applyAttributes(
        from source: File.Path,
        to destination: File.Path,
        options: borrowing Options
    ) throws(Error) {
        let wantsAttributes = options.preservation.contains(.extendedAttributes)
        let wantsACLs = options.preservation.contains(.acls)
        guard wantsAttributes || wantsACLs else { return }

        let names: [Swift.String]
        do throws(File.System.Metadata.Attributes.Error) {
            names = try File.System.Metadata.Attributes.list(at: source)
        } catch {
            if error.code == .notSupported { return }
            throw .metadataPreservationFailed(
                operation: "listxattr",
                code: error.code,
                message: "\(error)"
            )
        }

        do throws(File.System.Metadata.Attributes.Error) {
            for name in names {
                #if os(Linux)
                    let wanted =
                        name.hasPrefix("system.posix_acl_")
                        ? wantsACLs : wantsAttributes && name.hasPrefix("user.")
                #else
                    let wanted = wantsAttributes
                #endif
                guard wanted else { continue }
                guard let value = try File.System.Metadata.Attributes.get(name, at: source) else {
                    continue
                }
                try File.System.Metadata.Attributes.set(name, to: value.span, at: destination)
            }
        } catch {
            throw .metadataPreservationFailed(
                operation: "xattr",
                code: error.code,
                message: "\(error)"
            )
        }
    }
}
