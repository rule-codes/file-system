public import Kernel

extension File.System.Write.Streaming {

    public enum Error: Swift.Error, Equatable, Sendable {

        case parentVerificationFailed(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case fileCreationFailed(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case writeFailed(
            bytesWritten: Int,
            code: Error::Error.Code,
            message: Swift.String
        )

        case syncFailed(code: Error::Error.Code, message: Swift.String)

        case closeFailed(code: Error::Error.Code, message: Swift.String)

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

        case durabilityNotGuaranteed(path: File.Path, reason: Swift.String)

        case directorySyncFailedAfterCommit(
            path: File.Path,
            code: Error::Error.Code,
            message: Swift.String
        )

        case invalidState

        case randomGenerationFailed(code: Error::Error.Code, message: Swift.String)

        case userError(message: Swift.String)

        case invalidFillResult(produced: Int, capacity: Int)

        case invalidPath(Path::Path.Error)
    }
}

extension File.System.Write.Streaming.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .parentVerificationFailed(let path, let code, let message):
            return "Parent directory error '\(path)': \(message) (\(code))"

        case .fileCreationFailed(let path, let code, let message):
            return "Failed to create file '\(path)': \(message) (\(code))"

        case .writeFailed(let written, let code, let message):
            return "Write failed after \(written) bytes: \(message) (\(code))"

        case .syncFailed(let code, let message):
            return "Sync failed: \(message) (\(code))"

        case .closeFailed(let code, let message):
            return "Close failed: \(message) (\(code))"

        case .renameFailed(let from, let to, let code, let message):
            return "Rename failed '\(from)' → '\(to)': \(message) (\(code))"

        case .destinationExists(let path):
            return "Destination already exists (noClobber): \(path)"

        case .directorySyncFailed(let path, let code, let message):
            return "Directory sync failed '\(path)': \(message) (\(code))"

        case .durabilityNotGuaranteed(let path, let reason):
            return "Write to '\(path)' completed but durability not guaranteed: \(reason)"

        case .directorySyncFailedAfterCommit(let path, let code, let message):
            return "Directory sync failed after commit '\(path)': \(message) (\(code))"

        case .invalidState:
            return "Streaming write is not in a valid state for this operation"

        case .randomGenerationFailed(let code, let message):
            return "Random token generation failed: \(message) (\(code))"

        case .userError(let message):
            return "User-provided closure failed: \(message)"

        case .invalidFillResult(let produced, let capacity):
            return "Fill closure returned \(produced) bytes but buffer capacity is \(capacity)"

        case .invalidPath(let error):
            return "Invalid path: \(error)"
        }
    }
}

extension File.System.Write.Streaming.Error {

    init(_ error: File.System.Write.Error) {
        switch error {
        case .sync(let code, let msg):
            self = .syncFailed(code: code, message: msg)

        case .close(let code, let msg):
            self = .closeFailed(code: code, message: msg)

        case .rename(let from, let to, let code, let msg):
            self = .renameFailed(
                from: from,
                to: to,
                code: code,
                message: msg
            )

        case .exists(let path):
            self = .destinationExists(path: path)

        case .directory(let path, let code, let msg):
            self = .directorySyncFailedAfterCommit(
                path: path,
                code: code,
                message: msg
            )

        case .write(let written, _, let code, let msg):
            self = .writeFailed(
                bytesWritten: written,
                code: code,
                message: msg
            )

        case .random(let code, let msg):
            self = .randomGenerationFailed(
                code: code,
                message: msg
            )
        }
    }
}

extension File.System.Write.Streaming.Error: Swift.Hashable {}
