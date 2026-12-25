#if Watch
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(Linux) || os(Windows)

        import Synchronization

        extension File.Watch {

            internal final class Signal: Sendable {
                // SAFETY: resume() runs in a task cancellation handler, which is synchronous and off the actor; it must take the waiting continuation without an await.
                private let state = Mutex(State())
            }
        }

        extension File.Watch.Signal {
            private struct State {
                var raised = false
                var waiter: CheckedContinuation<Void, Never>?
            }

            internal func raise() {
                state.withLock { state in
                    state.raised = true
                    return state.waiter.take()
                }?.resume()
            }

            internal func resume() {
                state.withLock { $0.waiter.take() }?.resume()
            }

            internal func lower() -> Bool {
                state.withLock { state in
                    let raised = state.raised
                    state.raised = false
                    return raised
                }
            }

            internal func wait() async {
                await withTaskCancellationHandler {
                    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                        state.withLock { state in
                            if state.raised || Task.isCancelled {
                                continuation.resume()
                            } else {
                                state.waiter = continuation
                            }
                        }
                    }
                } onCancel: {
                    resume()
                }
            }
        }

    #endif
#endif
