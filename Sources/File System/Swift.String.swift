internal import Path
internal import String

extension Swift.String {

    internal init(_ message: Swift.String, followedBy path: borrowing File.Path) {
        #if os(Windows)
            self = message + Swift.String(path)
        #else
            let count = path.count
            self = unsafe path.view.withUnsafePointer { start in
                Swift.String(unsafeUninitializedCapacity: message.utf8.count + count) { buffer in
                    var end = unsafe buffer.initialize(fromContentsOf: message.utf8)
                    for index in 0..<count {
                        unsafe buffer.initializeElement(at: end, to: start[index])
                        end += 1
                    }
                    return end
                }
            }
        #endif
    }
}
