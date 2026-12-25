#if Watch
    #if os(Windows)

        import Microsoft_Windows_32_Kernel_IO

        extension File.Watch.Instance {

            internal struct Completion: Sendable {
                internal let key: UInt

                internal let count: UInt32

                internal let failed: Bool

                internal init(_ item: Microsoft.Windows32.Kernel.IO.Completion.Port.Dequeue.Item) {
                    self.key = UInt(item.key.rawValue)
                    self.count = item.bytes
                    self.failed = item.status != .ok
                }
            }
        }

    #endif
#endif
