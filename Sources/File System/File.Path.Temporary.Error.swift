extension File.Path.Temporary {
    public enum Error: Swift.Error, Equatable {
        case parent
        case component(File.Path.Component.Error)
        case directory(File.Path.Error)
    }
}

extension File.Path.Temporary.Error: Swift.Hashable {}
