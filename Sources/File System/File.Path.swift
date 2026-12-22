import Environment
import ISO_9899_String
import Kernel
public import Path

extension File.Path {

    @usableFromInline
    package init(__unchecked: Void, _ string: Swift.String) {
        self = Path::Path(stringLiteral: string)
    }

    @usableFromInline
    package init(matched string: Swift.String) {
        self.init(__unchecked: (), string)
    }

    @usableFromInline
    var parentOrSelf: Path::Path {
        parent ?? self
    }
}
