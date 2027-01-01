public import Kernel

extension File.Directory.Iterator {

    public enum Error: Swift.Error {

        case directory(Kernel.Directory.Error)
    }
}

extension File.Directory.Iterator.Error {

    public var isNotFound: Bool {
        self == .directory(.notFound)
    }

    public var isPermissionDenied: Bool {
        self == .directory(.permission)
    }

    public var isNotADirectory: Bool {
        self == .directory(.notDirectory)
    }

    public var isTooManyOpenFiles: Bool {
        self == .directory(.tooManyOpenFiles)
    }
}

extension File.Directory.Iterator.Error: Swift.Equatable {}

extension File.Directory.Iterator.Error: Swift.Hashable {}
