internal import Kernel

extension File.Path {

    public enum Application: Swift.Sendable {}
}

extension File.Path.Application {

    public static var support: File.Path {
        get throws(File.Path.Error) {
            try File.Path(Kernel.Application.support)
        }
    }
}
