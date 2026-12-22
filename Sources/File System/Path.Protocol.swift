public import Kernel
public import Path

extension Path.`Protocol` {

    @inlinable
    public var `extension`: Path.Extension? {
        lastComponent?.extension
    }

    @inlinable
    public var stem: Path.Stem? {
        lastComponent?.stem
    }
}
