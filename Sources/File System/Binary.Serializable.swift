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

extension Binary.Serializable {

    @available(*, deprecated, message: "rewrite: write(to: $0, intermediates: $1 ? .created : .required)")
    public func write(
        to path: File.Path,
        createIntermediates: Bool
    ) throws(File.System.Write.Atomic.Error) {
        try write(to: path, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: write(to: $0, intermediates: $2 ? .created : .required, options: $1)"
    )
    public func write(
        to path: File.Path,
        options: File.System.Write.Atomic.Options,
        createIntermediates: Bool
    ) throws(File.System.Write.Atomic.Error) {
        try write(to: path, intermediates: createIntermediates ? .created : .required, options: options)
    }

    @available(*, deprecated, message: "rewrite: write(to: $0, intermediates: $1 ? .created : .required)")
    public func write(
        to file: File,
        createIntermediates: Bool
    ) throws(File.System.Write.Atomic.Error) {
        try write(to: file, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: write(to: $0, intermediates: $2 ? .created : .required, options: $1)"
    )
    public func write(
        to file: File,
        options: File.System.Write.Atomic.Options,
        createIntermediates: Bool
    ) throws(File.System.Write.Atomic.Error) {
        try write(to: file, intermediates: createIntermediates ? .created : .required, options: options)
    }
}
