public import Kernel

#if !os(Windows)
    public import Kernel_File
#endif

extension File.System.Metadata {

    public enum Attributes {}
}

extension File.System.Metadata.Attributes {

    public typealias Error = Kernel.File.Attributes.Extended.Error
}

extension File.System.Metadata.Attributes {

    public static func list(
        at path: borrowing File.Path
    ) throws(Error) -> [Swift.String] {
        try Kernel.File.Attributes.Extended.list(path: path.view)
    }

    public static func get(
        _ name: Swift.String,
        at path: borrowing File.Path
    ) throws(Error) -> [Byte]? {
        do throws(Error) {
            return try Kernel.File.Attributes.Extended.get(name: name, path: path.view)
                .map(Byte.init(bitPattern:))
        } catch  where error.code == Error.notFound.code {
            return nil
        }
    }

    public static func set(
        _ name: Swift.String,
        to value: borrowing Swift.Span<Byte>,
        at path: borrowing File.Path
    ) throws(Error) {
        #if os(Windows)
            try unsafe Kernel.File.Attributes.Extended.set(
                name: name,
                value: value.bytes,
                path: path.view
            )
        #else
            try value.withUnsafeBytes { bytes throws(Error) in
                try unsafe Kernel.File.Attributes.Extended.set(
                    name: name,
                    value: bytes,
                    path: path.view
                )
            }
        #endif
    }

    public static func remove(
        _ name: Swift.String,
        at path: borrowing File.Path
    ) throws(Error) {
        do throws(Error) {
            try Kernel.File.Attributes.Extended.remove(name: name, path: path.view)
        } catch  where error.code == Error.notFound.code {
        }
    }
}
