public import Kernel

extension File.System.Read.Follow {

    struct Position: Sendable {

        var offset: Int64

        var inode: Kernel.Inode

        var device: Kernel.Device
    }
}
