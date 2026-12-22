extension File {

    public var parent: File? {
        path.parent.map(Self.init)
    }

    public var name: File.Path.Component {
        path.lastComponent ?? File.Path.Component(unchecked: ".")
    }

    public var `extension`: Path.Extension? {
        path.extension
    }

    public var stem: Path.Stem? {
        path.stem
    }

    public func appending(_ component: File.Path.Component) -> File {
        File(path / component)
    }

    public static func / (lhs: File, rhs: File.Path.Component) -> File {
        lhs.appending(rhs)
    }
}
