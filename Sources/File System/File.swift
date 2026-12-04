public import Path

public struct File: Hashable, Sendable {

    public let path: Self.Path

    public init(_ path: Self.Path) {
        self.path = path
    }
}

extension File {

    public typealias Path = Path::Path
}
