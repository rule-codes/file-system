internal import Environment

extension File.Path {

    public enum Application: Swift.Sendable {}
}

extension File.Path.Application {

    public static var support: File.Path {
        get throws(File.Path.Error) {
            #if os(Windows)
                let support: Swift.String = Environment.read("APPDATA") ?? ""
            #elseif canImport(Darwin)
                let support: Swift.String = Environment.read("HOME").map { $0 + "/Library/Application Support" } ?? ""
            #else
                let support: Swift.String =
                    Environment.read("XDG_DATA_HOME") ?? Environment.read("HOME").map { $0 + "/.local/share" } ?? ""
            #endif
            return try File.Path(support)
        }
    }
}
