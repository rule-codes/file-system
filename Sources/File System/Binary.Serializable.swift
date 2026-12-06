public import Binary
public import Kernel

extension Binary.Serializable {

    public func write(
        to path: File.Path,
        intermediates: File.System.Intermediates = .required,
        options: File.System.Write.Atomic.Options = .init()
    ) throws(File.System.Write.Atomic.Error) {
        try File.System.Write.Atomic.write(
            self,
            to: path,
            intermediates: intermediates,
            options: options
        )
    }

    public func write(
        to file: File,
        intermediates: File.System.Intermediates = .required,
        options: File.System.Write.Atomic.Options = .init()
    ) throws(File.System.Write.Atomic.Error) {
        try write(to: file.path, intermediates: intermediates, options: options)
    }
}
