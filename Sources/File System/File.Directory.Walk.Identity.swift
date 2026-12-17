import Kernel

extension File.Directory.Walk {

    @usableFromInline
    internal struct Identity: Hashable {
        let device: Kernel.Device
        let inode: Kernel.Inode
    }
}
