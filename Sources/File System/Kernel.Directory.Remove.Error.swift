internal import Kernel

extension Kernel.Directory.Remove.Error {
    internal var isRefused: Bool {
        #if os(Windows)
            self == .permission
        #else
            self == .permission || self == .notPermitted
        #endif
    }
}
