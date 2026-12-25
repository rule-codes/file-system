#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File {

            public struct Watch: Sendable {

                public let path: File.Path

                public let options: Options

                internal let existed: Bool

                public init(_ file: File, options: Options = Options()) {
                    self.path = file.path
                    self.options = options
                    self.existed = File.System.Stat.exists(at: file.path)
                }
            }
        }

        extension File {

            public func watch(options: File.Watch.Options = .init()) -> File.Watch {
                File.Watch(self, options: options)
            }
        }

        extension File.Watch: AsyncSequence {

            public typealias Element = File

            public typealias Failure = File.Watch.Error

            public func makeAsyncIterator() -> Iterator {
                Iterator(path: path, existed: existed, options: options)
            }
        }

    #endif
#endif
