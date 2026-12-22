extension File {

    public struct Directory: Hashable, Sendable {

        public let path: File.Path

        public init(_ path: File.Path) {
            self.path = path
        }

        public init(validating string: Swift.String) throws(Path::Path.Error) {
            self.path = try File.Path(string)
        }
    }
}

extension File.Directory {

    public subscript(_ name: File.Path.Component) -> File {
        File(path / name)
    }

    public subscript(file name: File.Path.Component) -> File {
        File(path / name)
    }

    public subscript(directory name: File.Path.Component) -> File.Directory {
        File.Directory(path / name)
    }

    public func subdirectory(_ name: File.Path.Component) -> File.Directory {
        File.Directory(path / name)
    }
}

extension File.Directory {

    public var parent: File.Directory? {
        path.parent.map(Self.init)
    }

    public var name: File.Path.Component {
        path.lastComponent ?? File.Path.Component(unchecked: ".")
    }

    public func appending(_ component: File.Path.Component) -> File.Directory {
        File.Directory(path / component)
    }

    public static func / (lhs: File.Directory, rhs: File.Path.Component) -> File.Directory {
        lhs.appending(rhs)
    }
}

extension File.Directory: CustomStringConvertible {
    public var description: Swift.String {
        Swift.String(path)
    }
}

extension File.Directory: CustomDebugStringConvertible {
    public var debugDescription: Swift.String {
        let quoted = Swift.String(path).debugDescription
        var result = ""
        result.reserveCapacity("File.Directory()".utf8.count + quoted.utf8.count)
        result += "File.Directory("
        result += quoted
        result += ")"
        return result
    }
}
