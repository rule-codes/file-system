import Kernel
import Kernel_File

extension File.System {

    public enum Read {}
}

extension File.System.Read {

    internal static func contents(
        of descriptor: borrowing Kernel.Descriptor,
        from offset: Kernel.File.Offset,
        count: Int
    ) throws(Kernel.IO.Read.Error) -> [Byte] {
        try [Byte](capacity: max(0, count)) { output throws(Kernel.IO.Read.Error) in
            try unsafe output.withUnsafeMutableBufferPointer { buffer, initialized throws(Kernel.IO.Read.Error) in
                let raw = UnsafeMutableRawBufferPointer(buffer)
                var total = 0
                var position = offset.underlying
                defer { initialized = total }
                while total < raw.count {
                    let read = Int(
                        clamping: try unsafe Kernel.IO.Read.pread(
                            descriptor,
                            into: UnsafeMutableRawBufferPointer(rebasing: raw[total...]),
                            at: Kernel.File.Offset(position)
                        )
                    )
                    let sum = total.addingReportingOverflow(read)
                    let next = position.addingReportingOverflow(Int64(read))
                    guard read > 0, !sum.overflow, sum.partialValue <= raw.count, !next.overflow else { break }
                    total = sum.partialValue
                    position = next.partialValue
                }
            }
        }
    }

    internal static func contents(
        of descriptor: borrowing Kernel.Descriptor,
        expecting size: Int
    ) throws(Kernel.IO.Read.Error) -> [Byte] {
        var contents: [Byte] = []
        if size > 0, size < Int.max {
            contents = try [Byte](capacity: size + 1) { output throws(Kernel.IO.Read.Error) in
                while output.count < size {
                    guard try Kernel.IO.Read.read(descriptor, into: &output) > 0 else { return }
                }
            }
            guard contents.count > size else { return contents }
        }
        try withUnsafeTemporaryAllocation(of: Byte.self, capacity: 4096) { piece throws(Kernel.IO.Read.Error) in
            var count: Int
            repeat {
                var output = unsafe OutputSpan(buffer: piece, initializedCount: 0)
                _ = try Kernel.IO.Read.read(descriptor, into: &output)
                count = unsafe output.finalize(for: piece)
                unsafe contents.append(contentsOf: piece[..<count])
                unsafe piece[..<count].deinitialize()
            } while count > 0
        }
        return contents
    }
}
