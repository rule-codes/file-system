public import Kernel

extension File.System.Write.Atomic {

    public enum Error: Swift.Error, Equatable, Sendable {

        case parentVerificationFailed(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case destinationStatFailed(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case tempFileCreationFailed(
            directory: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case writeFailed(
            bytesWritten: Int,
            bytesExpected: Int,
            code: Error::Error.Code,
            message: Swift.String
        )

        case syncFailed(code: Error::Error.Code, message: Swift.String)

        case closeFailed(code: Error::Error.Code, message: Swift.String)

        case metadataPreservationFailed(
            operation: Swift.String,
            code: Error::Error.Code,
            message: Swift.String
        )

        case renameFailed(
            from: File.Path,
            to: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case destinationExists(path: File.Path)

        case directorySyncFailed(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case directorySyncFailedAfterCommit(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case randomGenerationFailed(
            code: Error::Error.Code,
            operation: Swift.String,
            message: Swift.String
        )

        case platformIncompatible(operation: Swift.String, message: Swift.String)

        case invalidPath(Path::Path.Error)
    }
}

extension File.System.Write.Atomic.Error {

    public var isDestinationExists: Bool {
        if case .destinationExists = self { return true }
        return false
    }
}

extension File.System.Write.Atomic.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .parentVerificationFailed(let path, let code, let message):
            let text = Swift.String(path)
            let cause = "\(code)"
            var result = ""
            result.reserveCapacity(
                "Parent directory error '':  ()".utf8.count + text.utf8.count + message.utf8.count + cause.utf8.count
            )
            result += "Parent directory error '"
            result += text
            result += "': "
            result += message
            result += " ("
            result += cause
            result += ")"
            return result

        case .destinationStatFailed(let path, let code, let message):
            return "Failed to stat destination '\(path)': \(message) (\(code))"

        case .tempFileCreationFailed(let directory, let code, let message):
            return "Failed to create temp file in '\(directory)': \(message) (\(code))"

        case .writeFailed(let written, let expected, let code, let message):
            return "Write failed after \(written)/\(expected) bytes: \(message) (\(code))"

        case .syncFailed(let code, let message):
            return "Sync failed: \(message) (\(code))"

        case .closeFailed(let code, let message):
            return "Close failed: \(message) (\(code))"

        case .metadataPreservationFailed(let op, let code, let message):
            return "Metadata preservation failed (\(op)): \(message) (\(code))"

        case .renameFailed(let from, let to, let code, let message):
            return "Rename failed '\(from)' → '\(to)': \(message) (\(code))"

        case .destinationExists(let path):
            return "Destination already exists (noClobber): \(path)"

        case .directorySyncFailed(let path, let code, let message):
            return "Directory sync failed '\(path)': \(message) (\(code))"

        case .directorySyncFailedAfterCommit(let path, let code, let message):
            return "Directory sync failed after commit '\(path)': \(message) (\(code))"

        case .randomGenerationFailed(let code, let operation, let message):
            return "Random generation failed (\(operation)): \(message) (\(code))"

        case .platformIncompatible(let operation, let message):
            return "Platform incompatible (\(operation)): \(message)"

        case .invalidPath(let error):
            return "Invalid path: \(error)"
        }
    }
}

extension File.System.Write.Atomic.Error {

    public var code: Error::Error.Code? {
        switch self {
        case .parentVerificationFailed(_, let code, _),
            .destinationStatFailed(_, let code, _),
            .tempFileCreationFailed(_, let code, _),
            .writeFailed(_, _, let code, _),
            .syncFailed(let code, _),
            .closeFailed(let code, _),
            .metadataPreservationFailed(_, let code, _),
            .renameFailed(_, _, let code, _),
            .directorySyncFailed(_, let code, _),
            .directorySyncFailedAfterCommit(_, let code, _),
            .randomGenerationFailed(let code, _, _):
            code

        case .destinationExists:
            .exists

        case .platformIncompatible, .invalidPath:
            nil
        }
    }
}
