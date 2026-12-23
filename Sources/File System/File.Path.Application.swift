internal import Kernel

extension File.Path {

    public enum Application: Swift.Sendable {}
}

extension File.Path.Application {

    public static var support: File.Path {
        get throws(File.Path.Error) {
            guard let path = Kernel.Folder.data.path else { throw .empty }
            return path
        }
    }
}
