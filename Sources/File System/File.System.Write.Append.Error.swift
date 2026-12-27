public import Kernel
import Kernel_File

extension File.System.Write.Append {

    public enum Error: Swift.Error, Sendable {

        case open(Kernel.File.Open.Error)

        case write(Kernel.IO.Write.Error)

        case shortWrite(written: Int, expected: Int)
    }
}

extension File.System.Write.Append.Error {

    public var isNotFound: Bool {
        switch self {
        case .open(let e):
            if case .path(.notFound) = e { return true }
            return false

        default:
            return false
        }
    }

    public var isPermissionDenied: Bool {
        switch self {
        case .open(let e):
            if case .platform(let p) = e, p.code.isPermissionDenied { return true }
            return false

        default:
            return false
        }
    }

    public var isDirectory: Bool {
        switch self {
        case .open(let e):
            if case .path(.isDirectory) = e { return true }
            return false

        default:
            return false
        }
    }

    public var isReadOnly: Bool {
        switch self {
        case .open(let e):
            if case .platform(let p) = e, p.code.isReadOnly { return true }
            return false

        default:
            return false
        }
    }

    public var isNoSpace: Bool {
        switch self {
        case .open(let e):
            if case .platform(let p) = e, p.code.isNoSpace { return true }
            return false

        case .write(let e):
            if case .platform(let p) = e, p.code.isNoSpace { return true }
            return false

        case .shortWrite:
            return false
        }
    }
}

extension File.System.Write.Append {

    @usableFromInline
    internal static func advance(
        totalWritten: Int,
        by writtenThisCall: Int,
        expected: Int
    ) throws(Self.Error) -> Int {
        let total = totalWritten.addingReportingOverflow(writtenThisCall)
        guard writtenThisCall > 0, !total.overflow, total.partialValue <= expected else {
            throw .shortWrite(written: totalWritten, expected: expected)
        }
        return total.partialValue
    }
}

extension File.System.Write.Append {

    public static func append(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing File.Path,
        options: File.System.Create.Options = .init()
    ) throws(Self.Error) {

        var descriptor: Kernel.Descriptor = .invalid
        do throws(Kernel.File.Open.Error) {
            descriptor = try Kernel.File.Open.open(
                path: path.view,
                mode: .write,
                permissions: (options.permissions ?? File.System.Metadata.Permissions.default.file).kernel,
                options: [.create, .append]
            )
        } catch {
            throw .open(error)
        }

        var totalWritten = 0
        while totalWritten < bytes.count {
            let written: Int
            do throws(Kernel.IO.Write.Error) {
                written = Int(clamping: try Kernel.IO.Write.write(descriptor, from: bytes.extracting(totalWritten...)))
            } catch {

                #if !os(Windows)
                    if case .platform(let kernelError) = error,
                        kernelError.code == Error::Error.Code.EINTR
                    {
                        continue
                    }
                #endif
                throw .write(error)
            }
            totalWritten = try Self.advance(
                totalWritten: totalWritten,
                by: written,
                expected: bytes.count
            )
        }
    }
}

extension File.System.Write.Append.Error: Swift.Equatable {}
