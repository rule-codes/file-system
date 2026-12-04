extension File.System.Parent.Check {

    public enum Operation: Swift.String, Sendable {
        case stat = "stat(parent)"
        case getFileAttributes = "GetFileAttributesW(parent)"
    }
}
