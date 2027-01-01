public import Kernel

extension File.Handle {

    public enum Error: Swift.Error {

        case write(Kernel.IO.Write.Error)

        case shortWrite(written: Int, expected: Int)
    }
}

extension File.Handle.Error {

    public var isShortWrite: Bool {
        if case .shortWrite = self { return true }
        return false
    }
}

extension File.Handle {

    @usableFromInline
    internal static func advance(
        totalWritten: Int,
        by writtenThisCall: Int,
        expected: Int
    ) throws(File.Handle.Error) -> Int {
        let total = totalWritten.addingReportingOverflow(writtenThisCall)
        guard writtenThisCall > 0, !total.overflow, total.partialValue <= expected else {
            throw .shortWrite(written: totalWritten, expected: expected)
        }
        return total.partialValue
    }
}

extension File.Handle.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .write(let error):
            return "Write failed: \(error)"

        case .shortWrite(let written, let expected):
            return "Short write: wrote \(written) of \(expected) bytes, write() returned 0"
        }
    }
}

extension File.Handle.Error: Swift.Equatable {}

extension File.Handle.Error: Swift.Hashable {}
