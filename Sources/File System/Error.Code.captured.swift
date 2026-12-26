import Kernel

extension Error::Error.Code {

    internal static func captured() -> Self {
        #if os(Windows)
            Error::Error.captureLastError()
        #else
            captureErrno()
        #endif
    }
}
