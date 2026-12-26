#if !os(Windows)

    public import Kernel

    extension File.System.Create.Directory.Error {

        public var code: Error::Error.Code {
            switch self {
            case .mkdir(.notFound): .ENOENT
            case .mkdir(.permission): .EACCES
            case .mkdir(.exists): .EEXIST
            case .mkdir(.notDirectory): .ENOTDIR
            case .mkdir(.readOnly): .EROFS
            case .mkdir(.noSpace): .ENOSPC
            case .mkdir(.loop): .ELOOP
            case .mkdir(.nameTooLong): .ENAMETOOLONG
            case .mkdir(.platform(let error)): error.code
            }
        }
    }

#endif
