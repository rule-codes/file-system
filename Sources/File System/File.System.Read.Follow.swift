public import Kernel
import Kernel_File

extension File.System.Read {

    public struct Follow: Sendable {

        public let path: File.Path

        public let head: Kernel.File.Size

        public let tail: Kernel.File.Size

        var position: Position?

        var carried: [Byte]

        var isDiscarding: Bool

        public init(path: File.Path, head: Kernel.File.Size, tail: Kernel.File.Size) {
            self.path = path
            self.head = head
            self.tail = tail
            self.position = nil
            self.carried = []
            self.isDiscarding = false
        }
    }
}

extension File.System.Read.Follow {

    public mutating func advance() throws(Self.Error) -> Batch {
        let info: File.System.Metadata.Info
        do throws(Kernel.File.Stats.Error) {
            info = try File.System.Stat.info(at: path)
        } catch {
            throw .stat(error)
        }
        let size = info.size.underlying
        let limit = Swift.max(tail.underlying, 0)

        if let position, position.inode == info.inode, position.device == info.device, size >= position.offset,
            size - position.offset <= limit
        {
            var lines: [[Byte]] = []
            let skipped = try read(from: position.offset, count: size - position.offset, into: &lines, info: info)
            return Batch(lines: lines, continuity: skipped ? .broken : .continuous)
        }

        let isFirst = position == nil
        carried = []
        isDiscarding = false
        var lines: [[Byte]] = []
        let first = Swift.max(head.underlying, 0)
        if isFirst, size <= first.addingReportingOverflow(limit).partialValue {
            let skipped = try read(from: 0, count: size, into: &lines, info: info)
            return Batch(lines: lines, continuity: skipped ? .broken : .continuous)
        }
        var isBroken = !isFirst
        if isFirst {
            _ = try read(from: 0, count: Swift.min(first, size), into: &lines, info: info)
            carried = []
            isBroken = true
        }
        isDiscarding = size > limit
        let start = size > limit ? size - limit - 1 : 0
        let skipped = try read(from: start, count: size - start, into: &lines, info: info)
        return Batch(lines: lines, continuity: isBroken || skipped ? .broken : .continuous)
    }
}

extension File.System.Read.Follow {

    private mutating func read(
        from offset: Int64,
        count: Int64,
        into lines: inout [[Byte]],
        info: File.System.Metadata.Info
    ) throws(Self.Error) -> Bool {
        let bytes: [Byte]
        do throws(File.System.Read.Range.Error) {
            bytes = try File.System.Read.Range.bytes(at: path, from: .init(offset), count: .init(count))
        } catch {
            throw .read(error)
        }
        position = Position(offset: offset + Int64(bytes.count), inode: info.inode, device: info.device)
        return split(bytes, into: &lines)
    }

    private mutating func split(_ bytes: [Byte], into lines: inout [[Byte]]) -> Bool {
        let newline = Byte(bitPattern: 10)
        let limit = Int(clamping: Swift.max(tail.underlying, 0))
        var skipped = false
        var start = bytes.startIndex
        while let end = bytes[start...].firstIndex(of: newline) {
            if isDiscarding {
                isDiscarding = false
            } else if carried.count + (end - start) <= limit {
                lines.append(carried + bytes[start..<end])
            } else {
                skipped = true
            }
            carried = []
            start = end + 1
        }
        guard !isDiscarding else { return skipped }
        if carried.count + (bytes.endIndex - start) <= limit {
            carried.append(contentsOf: bytes[start...])
        } else {
            carried = []
            isDiscarding = true
            skipped = true
        }
        return skipped
    }
}
