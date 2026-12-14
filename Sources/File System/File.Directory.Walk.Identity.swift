import Kernel

extension File.Directory.Walk {

    @usableFromInline
    internal struct Identity: Hashable {
        let device: POSIX.Kernel.Device
        let inode: POSIX.Kernel.Inode
    }
}
