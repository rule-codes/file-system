#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        extension File.Watch {
            public struct Iterator: AsyncIteratorProtocol, Sendable {
                private let path: File.Path

                private let options: Options

                private let existed: Bool

                private var state: State?

                internal init(path: File.Path, existed: Bool, options: Options) {
                    self.path = path
                    self.options = options
                    self.existed = existed
                }
            }
        }

        extension File.Watch.Iterator {
            public mutating func next(
                isolation actor: isolated (any Actor)? = #isolation
            ) async throws(File.Watch.Error) -> File? {
                let state: File.Watch.State
                if let started = self.state {
                    state = started
                } else {
                    state = try File.Watch.State(path: path, existed: existed, options: options)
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
