#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File.Watch {
            public struct Iterator: AsyncIteratorProtocol, Sendable {
                private let path: File.Path

                private let options: Options

                private var state: State?

                internal init(path: File.Path, options: Options) {
                    self.path = path
                    self.options = options
                }
            }
        }

        extension File.Watch.Iterator {
            public mutating func next(
                isolation actor: isolated (any Actor)? = #isolation
            ) async throws(File.Watch.Error) -> File? {
                if state == nil {
                    state = try File.Watch.State(path: path, options: options)
                }
                guard let state else { return nil }
                let result = await withTaskCancellationHandler {
                    await state.next()
                } onCancel: {
                    state.resume()
                }
                return try result.get()
            }
        }

    #endif
#endif
