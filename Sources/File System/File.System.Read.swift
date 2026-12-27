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
                    let read: Int
                    do throws(Kernel.IO.Read.Error) {
                        read = Int(
                            clamping: try unsafe Kernel.IO.Read.pread(
                                descriptor,
                                into: UnsafeMutableRawBufferPointer(rebasing: raw[total...]),
                                at: Kernel.File.Offset(position)
                            )
                        )
                    } catch {

                        #if !os(Windows)
                            if case .platform(let kernelError) = error,
                                kernelError.code == Error::Error.Code.EINTR
                            {
                                continue
                            }
                        #endif
                        throw error
                    }
                    let sum = total.addingReportingOverflow(read)
                    let next = position.addingReportingOverflow(Int64(read))
                    guard read > 0, !sum.overflow, sum.partialValue <= raw.count, !next.overflow else { break }
                    total = sum.partialValue
                    position = next.partialValue
                }
            }
        }
    }
}
