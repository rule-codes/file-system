#if os(Linux) && (arch(x86_64) || arch(arm64))
    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif

    import Kernel

    extension Kernel {
        enum Fault: Sendable {
            case write, close, stat, pread, flush, flushData, permissions, owner, times, attributes, attribute, random, open
            case status, creation, entries, target, link, unlink, folder, removal, mode, rename
        }
    }

    extension Kernel.Fault {
        private var number: UInt64 {
            #if arch(x86_64)
                switch self {
                case .write: 1
                case .close: 3
                case .stat: 5
                case .pread: 17
                case .flush: 74
                case .flushData: 75
                case .permissions: 91
                case .owner: 93
                case .attribute: 191
                case .attributes: 194
                case .open: 257
                case .times: 280
                case .random: 318
                case .status: 262
                case .creation: 332
                case .entries: 217
                case .target: 89
                case .link: 88
                case .unlink: 87
                case .folder: 83
                case .removal: 84
                case .mode: 90
                case .rename: 316
                }
            #else
                switch self {
                case .write: 64
                case .close: 57
                case .stat: 80
                case .pread: 67
                case .flush: 82
                case .flushData: 83
                case .permissions: 52
                case .owner: 55
                case .attribute: 8
                case .attributes: 11
                case .open: 56
                case .times: 88
                case .random: 278
                case .status: 79
                case .creation: 291
                case .entries: 61
                case .target: 78
                case .link: 36
                case .unlink: 35
                case .folder: 34
                case .removal: 35
                case .mode: 53
                case .rename: 276
                }
            #endif
        }

        private func filter(_ code: Int32) -> [UInt64] {
            let allow: UInt64 = 0x06 | 0x7FFF_0000 << 32
            let refuse: UInt64 = 0x06 | (0x5_0000 | UInt64(code)) << 32
            let load: UInt64 = 0x20
            guard self == .open else {
                return [load, 0x15 | 1 << 24 | number << 32, refuse, allow]
            }
            let flags: UInt64 = 0x20 | 32 << 32
            let creates: UInt64 = 0x45 | 1 << 16 | UInt64(O_CREAT) << 32
            return [load, 0x15 | 3 << 24 | number << 32, flags, creates, refuse, allow]
        }

        @unsafe private struct Program {
            let count: UInt16
            let filter: UnsafePointer<UInt64>
        }

        private final class Run {
            let body: () throws -> Void
            let filter: [UInt64]
            var isInstalled = false
            var error: (any Swift.Error)?

            init(_ filter: [UInt64], _ body: @escaping () throws -> Void) {
                self.filter = filter
                self.body = body
            }

            func callAsFunction() {
                typealias Control = @convention(c) (CInt, UInt, UInt, UInt, UInt) -> CInt
                guard let symbol = unsafe dlsym(nil, "prctl") else { return }
                let control = withUnsafePointer(to: symbol) { unsafe UnsafeRawPointer($0).load(as: Control.self) }
                isInstalled = filter.withUnsafeBufferPointer { filter in
                    guard let start = filter.baseAddress, control(38, 1, 0, 0, 0) == 0 else { return false }
                    return unsafe withUnsafePointer(to: Program(count: UInt16(filter.count), filter: start)) {
                        control(22, 2, UInt(bitPattern: $0), 0, 0) == 0
                    }
                }
                guard isInstalled else { return }
                if case .failure(let error) = Result(catching: body) { self.error = error }
            }
        }

        struct Unavailable: Swift.Error {}

        func error(_ code: Error::Error.Code, in body: @escaping () throws -> Void) throws -> (any Swift.Error)? {
            let run = Run(filter(code.posix ?? 0), body)
            var thread = pthread_t()
            let started = unsafe pthread_create(
                &thread,
                nil,
                { run in
                    if let run = unsafe run { unsafe Unmanaged<Run>.fromOpaque(run).takeUnretainedValue()() }
                    return nil
                },
                Unmanaged.passUnretained(run).toOpaque()
            )
            guard started == 0, pthread_join(thread, nil) == 0, run.isInstalled else { throw Unavailable() }
            return run.error
        }
    }
#endif
