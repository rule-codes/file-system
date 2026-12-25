public import Kernel
import Kernel_File

extension File.System.Read {

    public enum Range {}
}

extension File.System.Read.Range {

    public static func bytes(
        at path: borrowing File.Path,
        from offset: Kernel.File.Offset,
        count: Kernel.File.Size
    ) throws(Self.Error) -> [Byte] {
        let count = Int(count.underlying)
        guard count > 0 else { return [] }

        var descriptor: Kernel.Descriptor = .invalid
        do throws(Kernel.File.Open.Error) {
            descriptor = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: Kernel.File.Permissions(rawValue: 0), options: [])
        } catch {
            throw .open(error)
        }

        do throws(Kernel.IO.Read.Error) {
            return try File.System.Read.contents(of: descriptor, from: offset, count: count)
        } catch {
            throw .read(error)
        }
    }
}
