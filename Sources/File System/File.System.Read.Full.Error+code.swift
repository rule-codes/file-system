#if !os(Windows)

    public import Kernel

    extension File.System.Read.Full.Error {

        public var code: Error::Error.Code {
            switch self {
            case .open(let error): error.code
            case .stat(.handle(let error)): error.code
            case .stat(.platform(let error)): error.code
            case .read(let error): error.code
            case .isDirectory: .EISDIR
            }
        }
    }

#endif
