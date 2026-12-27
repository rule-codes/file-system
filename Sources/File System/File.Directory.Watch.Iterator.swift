#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File.Directory.Watch {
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

        extension File.Directory.Watch.Iterator {
            public mutating func next(
                isolation actor: isolated (any Actor)? = #isolation
            ) async throws(File.Directory.Watch.Error) -> File.Directory? {
                if state == nil {
                    state = try File.Directory.Watch.State(path: path, options: options)
                }
                guard let state else { return nil }
                let result = await withTaskCancellationHandler {
                    await state.next()
                } onCancel: {
                    state.resume()
                }
                switch result {
                case .success(let change): return change
                case .failure(let error): throw error
                }
            }
        }

    #endif
#endif
