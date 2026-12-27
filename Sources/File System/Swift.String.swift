internal import Path
internal import String

extension Swift.String {

    internal init(_ message: Swift.String, followedBy path: borrowing File.Path) {
        #if os(Windows)
            self = message + Swift.String(path)
        #else
            let units = path.view.span
            self = withTemporaryAllocation(of: UInt8.self, capacity: message.utf8.count + units.count) { output in
                for unit in message.utf8 where !output.isFull { output.append(unit) }
                for index in units.indices where !output.isFull { output.append(units[index]) }
                return output.span.withUnsafeBufferPointer { unsafe Swift.String(decoding: $0, as: UTF8.self) }
            }
        #endif
    }
}
