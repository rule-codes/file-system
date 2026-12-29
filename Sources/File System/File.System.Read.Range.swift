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
            descriptor = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: Kernel.File.Permissions(rawValue: 0), options: [.execClose])
        } catch {
            throw .open(error)
        }

        do throws(Kernel.IO.Read.Error) {
            return try contents(of: descriptor, from: offset, count: count)
        } catch {
            throw .read(error)
        }
    }
}

extension File.System.Read.Range {

    private static func contents(
        of descriptor: borrowing Kernel.Descriptor,
        from offset: Kernel.File.Offset,
        count: Int
    ) throws(Kernel.IO.Read.Error) -> [Byte] {
        let part = count <= 65_536 ? count : Swift.min(count, extent(of: descriptor, from: offset) ?? 65_536)
        var contents = try File.System.Read.contents(of: descriptor, from: offset, count: part)
        var isFull = contents.count == part
        while isFull, contents.count < count {
            let position = offset.underlying.addingReportingOverflow(Int64(contents.count))
            let next = try File.System.Read.contents(
                of: descriptor,
                from: Kernel.File.Offset(position.partialValue),
                count: Swift.min(count.subtractingReportingOverflow(contents.count).partialValue, 65_536)
            )
            contents.append(contentsOf: next)
            isFull = !next.isEmpty
        }
        return contents
    }

    private static func extent(of descriptor: borrowing Kernel.Descriptor, from offset: Kernel.File.Offset) -> Int? {
        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try Kernel.File.Stats.get(descriptor: descriptor)
        } catch {
            return nil
        }
        let left = stats.size.underlying.subtractingReportingOverflow(offset.underlying)
        guard offset.underlying >= 0, left.partialValue > 0 else { return nil }
        return Int(left.partialValue)
    }
}
