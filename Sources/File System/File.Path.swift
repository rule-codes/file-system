import Environment
import ISO_9899_String
import Kernel
public import Path

extension File.Path {

    @usableFromInline
    package init(matched string: Swift.String) {
        #if os(Windows)
            let units = Swift.Array(string.utf16)
            self.init(units.span)
        #else
            self.init(string.utf8.span)
        #endif
    }

    @usableFromInline
    var parentOrSelf: Path::Path {
        parent ?? self
    }
}
