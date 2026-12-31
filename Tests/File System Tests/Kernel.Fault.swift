#if os(Linux) && (arch(x86_64) || arch(arm64))
    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif

    import Kernel
    import Synchronization

    extension Kernel {
        enum Fault: Sendable {
            case write, close, stat, read, pread, flush, flushData, permissions, owner, times, attributes, attribute, open, list, events, watch, poll
            case status, creation, target, link, unlink, folder, removal, mode, rename, setup, notify, inheritable
        }
    }

    extension Kernel.Fault {
        private var number: UInt64 {
            #if arch(x86_64)
                switch self {
                case .events: 0
                case .read: 0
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
                case .list: 217
                case .watch: 254
                case .open: 257
                case .times: 280
                case .poll: 291
                case .status: 262
                case .creation: 332
                case .target: 89
                case .link: 88
                case .unlink: 87
                case .folder: 83
                case .removal: 84
                case .mode: 90
                case .rename: 316
                case .notify: 294
                case .setup: 425
                case .inheritable: 257
                }
            #else
                switch self {
                case .poll: 20
                case .watch: 27
                case .list: 61
                case .events: 63
                case .read: 63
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
                case .status: 79
                case .creation: 291
                case .target: 78
                case .link: 36
                case .unlink: 35
                case .folder: 34
                case .removal: 35
                case .mode: 53
                case .rename: 276
                case .notify: 26
                case .setup: 425
                case .inheritable: 56
                }
            #endif
        }

        private func filter(refusing action: UInt64) -> [UInt64] {
            let allow: UInt64 = 0x06 | 0x7FFF_0000 << 32
            let refuse: UInt64 = 0x06 | action << 32
            let load: UInt64 = 0x20
            let argument: UInt64 = 0x20 | 32 << 32
            let spares: UInt64
            switch self {
            case .open: spares = 0x45 | 1 << 16 | UInt64(O_CREAT) << 32
            case .inheritable: spares = 0x45 | 1 << 16 | UInt64(O_CLOEXEC) << 32
            case .events: spares = 0x15 | 1 << 24 | 16384 << 32
            default: return [load, 0x15 | 1 << 24 | number << 32, refuse, allow]
            }
            return [load, 0x15 | 3 << 24 | number << 32, argument, spares, refuse, allow]
        }

        @unsafe private struct Program {
            let count: UInt16
            let filter: UnsafePointer<UInt64>
        }

        private final class Run {
            let body: () throws -> Void
            let filter: [UInt64]
            let flags: UInt
            let listener = Atomic<CLong>(0)
            var isInstalled = false
            var error: (any Swift.Error)?

            init(_ filter: [UInt64], flags: UInt, _ body: @escaping () throws -> Void) {
                self.filter = filter
                self.flags = flags
                self.body = body
            }

            func callAsFunction() {
                typealias Control = @convention(c) (CInt, UInt, UInt, UInt, UInt) -> CInt
                typealias Call = @convention(c) (CLong, UInt, UInt, UInt) -> CLong
                guard let symbol = unsafe dlsym(nil, "prctl"), let gate = unsafe dlsym(nil, "syscall") else { return }
                let control = withUnsafePointer(to: symbol) { unsafe UnsafeRawPointer($0).load(as: Control.self) }
                let call = withUnsafePointer(to: gate) { unsafe UnsafeRawPointer($0).load(as: Call.self) }
                #if arch(x86_64)
                    let seccomp = 317
                #else
                    let seccomp = 277
                #endif
                let result = filter.withUnsafeBufferPointer { filter -> CLong in
                    guard let start = filter.baseAddress, control(38, 1, 0, 0, 0) == 0 else { return -1 }
                    return unsafe withUnsafePointer(to: Program(count: UInt16(filter.count), filter: start)) {
                        call(seccomp, 1, flags, UInt(bitPattern: $0))
                    }
                }
                isInstalled = result >= 0
                listener.store(isInstalled ? result : -1, ordering: .releasing)
                guard isInstalled else { return }
                if case .failure(let error) = Result(catching: body) { self.error = error }
            }
        }

        struct Unavailable: Swift.Error {}

        func error(_ code: Error::Error.Code, onEveryThread isShared: Bool = false, in body: @escaping () throws -> Void) throws -> (any Swift.Error)? {
            try Self.start(Run(filter(refusing: 0x5_0000 | UInt64(code.posix ?? 0)), flags: isShared ? 1 : 0, body)) { _ in }
        }

        func error(_ code: Error::Error.Code, onCall index: Int, in body: @escaping () throws -> Void) throws -> (any Swift.Error)? {
            try Self.start(Run(filter(refusing: 0x7FC0_0000), flags: 8, body)) { run in
                var listener: CLong = 0
                while listener == 0 {
                    listener = run.listener.load(ordering: .acquiring)
                    sched_yield()
                }
                guard listener > 0 else { return }
                Calls(listener: CInt(listener)).answer { $0 == index ? code.posix ?? 0 : nil }
            }
        }

        private static func start(_ run: Run, watching: (Run) -> Void) throws -> (any Swift.Error)? {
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
            if started == 0 { watching(run) }
            guard started == 0, pthread_join(thread, nil) == 0, run.isInstalled else { throw Unavailable() }
            return run.error
        }
    }

    private struct Calls {
        let listener: CInt

        func answer(with refusal: (Int) -> Int32?) {
            var count = 0
            var state = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            while unsafe poll(&state, 1, -1) >= 0, Int32(state.revents) & POLLIN != 0 {
                var request = [UInt64](repeating: 0, count: 10)
                guard unsafe ioctl(listener, 0xC050_2100, &request) == 0 else { continue }
                let refused = refusal(count).map { UInt64(UInt32(bitPattern: -$0)) }
                var reply: [UInt64] = [request[0], 0, refused ?? 1 << 32]
                _ = unsafe ioctl(listener, 0xC018_2101, &reply)
                count += 1
            }
            close(listener)
        }
    }
#endif
