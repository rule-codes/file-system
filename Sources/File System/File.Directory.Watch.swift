#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File.Directory {

            public struct Watch: Sendable {

                public let path: File.Path

                public let options: Options

                public init(_ directory: File.Directory, options: Options = Options()) {
                    self.path = directory.path
                    self.options = options
                }
            }
        }

        extension File.Directory {

            public func watch(options: File.Directory.Watch.Options = .init()) -> File.Directory.Watch {
                File.Directory.Watch(self, options: options)
            }
        }

        extension File.Directory.Watch: AsyncSequence {

            public typealias Element = File.Directory

            public typealias Failure = File.Directory.Watch.Error

            public func makeAsyncIterator() -> Iterator {
                Iterator(path: path, options: options)
            }
        }

    #endif
#endif
