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
        var failure: Kernel.IO.Read.Error?
        let contents = unsafe [Byte](unsafeUninitializedCapacity: count) { buffer, total in
            let raw = UnsafeMutableRawBufferPointer(buffer)
            while total < count {
                let slice = unsafe UnsafeMutableRawBufferPointer(rebasing: raw[total...])
                do throws(Kernel.IO.Read.Error) {
                    let read = try unsafe Kernel.IO.Read.pread(
                        descriptor,
                        into: slice,
                        at: Kernel.File.Offset(offset.underlying + Int64(total))
                    )
                    guard read > 0 else { break }
                    total += Int(clamping: read)
                } catch {

                    #if !os(Windows)
                        if case .platform(let kernelError) = error,
                            kernelError.code == Error::Error.Code.EINTR
                        {
                            continue
                        }
                    #endif
                    failure = error
                    break
                }
            }
        }
        if let failure {
            throw failure
        }
        return contents
    }
}
