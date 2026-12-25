#if Watch
    #if os(Windows)

        import Microsoft_Windows_32_Kernel_IO

        extension File.Watch.Instance {
            internal final class Port: Sendable {
                internal let descriptor: Microsoft.Windows32.Kernel.Descriptor

                internal init(descriptor: consuming Microsoft.Windows32.Kernel.Descriptor) {
                    self.descriptor = descriptor
                }
            }
        }

    #endif
#endif
