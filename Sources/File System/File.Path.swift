import Environment
import ISO_9899_String
import Kernel
public import Path

extension File.Path {

    @usableFromInline
    package init(__unchecked: Void, _ path: Path::Path) {
        self = path
    }

    @usableFromInline
    package init(__unchecked: Void, _ string: Swift.String) {
        self = Path::Path(stringLiteral: string)
    }

    /// A path the file system gave back, such as a glob match.
    @usableFromInline
    package init(matched string: Swift.String) {
        self.init(__unchecked: (), string)
    }

    @usableFromInline
    var parentOrSelf: Path::Path {
        parent ?? self
    }
}

#if !os(Windows)

    extension File.Path {

        @usableFromInline
        internal init(cString: UnsafePointer<CChar>) {
            let string = unsafe Swift.String(cString: cString)
            self = Path::Path(stringLiteral: string)
        }
    }

#endif
