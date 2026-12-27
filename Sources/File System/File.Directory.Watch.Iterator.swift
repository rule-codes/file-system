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
                let state: File.Directory.Watch.State
                if let started = self.state {
                    state = started
                } else {
                    state = try File.Directory.Watch.State(path: path, options: options)
                    self.state = state
                }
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
