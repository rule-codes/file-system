public import Kernel
#if os(Windows)
    import WinSDK
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif canImport(Darwin)
    import Darwin
#endif

public enum Test {}

extension Test {

    public enum Delay {}
}

extension Test.Delay {

    public static func milliseconds(_ ms: UInt32) {
        #if os(Windows)
            Sleep(ms)
        #elseif canImport(Glibc) || canImport(Musl) || canImport(Darwin)
            usleep(ms * 1_000)
        #endif
    }
}

extension Test {

    public enum Retry {}
}

extension Test.Retry {

    /// Runs `body` up to `attempts` times, with `delay` milliseconds between attempts, and returns its first result.
    /// The error of the last attempt is thrown.
    public static func run<T, E: Swift.Error>(
        attempts: Cardinal,
        delay: UInt32 = 50,
        _ body: () throws(E) -> T
    ) throws(E) -> T {
        precondition(attempts >= .one, "attempts must be >= 1")
        let retries = Int(clamping: attempts) - 1
        for _ in 0..<retries {
            do throws(E) {
                return try body()
            } catch {
                Test.Delay.milliseconds(delay)
            }
        }

        return try body()
    }

    @available(*, deprecated, message: "rewrite: run(attempts: Cardinal(UInt(clamping: $0)), $1)")
    public static func withDelay<T>(
        attempts: Int,
        _ body: () throws -> T
    ) rethrows -> T {
        try run(attempts: Cardinal(UInt(clamping: attempts)), body)
    }

    @available(*, deprecated, message: "rewrite: run(attempts: Cardinal(UInt(clamping: $0)), delay: $1, $2)")
    public static func withDelay<T>(
        attempts: Int,
        delayMs: UInt32,
        _ body: () throws -> T
    ) rethrows -> T {
        try run(attempts: Cardinal(UInt(clamping: attempts)), delay: delayMs, body)
    }
}
