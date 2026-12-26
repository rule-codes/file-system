import Kernel

extension File.System.Write {

    internal enum Error: Swift.Error, Sendable {
        case sync(code: Error::Error.Code, Swift.String)
        case close(code: Error::Error.Code, Swift.String)
        case rename(from: File.Path, to: File.Path, code: Error::Error.Code, Swift.String)
        case exists(path: File.Path)
        case directory(path: File.Path, code: Error::Error.Code, Swift.String)
        case write(written: Int, expected: Int, code: Error::Error.Code, Swift.String)
        case random(code: Error::Error.Code, Swift.String)
    }
}
