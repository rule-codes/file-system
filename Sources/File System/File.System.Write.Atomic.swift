import Binary
public import Kernel

extension File.System.Write {

    public enum Atomic {}
}

extension File.System.Write.Atomic {

    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try ensureParent(for: path, intermediates: intermediates)
        try Self.write(bytes, to: path.view, options: options)
    }
}

extension File.System.Write.Atomic {

    public static func write<S: Binary.Serializable>(
        _ value: S,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try S.withSerializedBytes(value) {
            (span: borrowing Swift.Span<Byte>) throws(Error) in
            try write(span, to: path, intermediates: intermediates, options: options)
        }
    }
}

extension File.System.Write.Atomic {
    private static func ensureParent(
        for path: borrowing File.Path,
        intermediates: File.System.Intermediates
    ) throws(Error) {
        guard intermediates == .created else { return }
        let parent = path.parentOrSelf
        do throws(File.System.Parent.Check.Error) {
            try File.System.Parent.Check.verify(parent, intermediates: .created)
        } catch {
            throw .parentVerificationFailed(
                path: parent,
                code: ._notFound,
                message: "\(error)"
            )
        }
    }
}

extension File.System.Write.Atomic {

    /// Writes `bytes` to `path`, or, when that name is taken, to the first free name beside it, numbered as
    /// ``File/Path/Component/numbered(_:)`` gives: `Report 2.pdf`, then `Report 3.pdf`. Each try writes with
    /// ``Strategy/noClobber``, whatever `options` asks, so nothing already there is replaced.
    ///
    /// - Returns: Where the bytes were written.
    @discardableResult
    public static func free(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) -> File.Path {
        var options = options
        options.strategy = .noClobber
        guard let folder = path.parent, let name = path.components.last else {
            try write(bytes, to: path, intermediates: intermediates, options: options)
            return path
        }
        var number: Cardinal = .one
        while true {
            let candidate = folder / name.numbered(number)
            do throws(Error) {
                try write(bytes, to: candidate, intermediates: intermediates, options: options)
                return candidate
            } catch where error.isDestinationExists {
                number = number + .one
            }
        }
    }
}

extension File.System.Write.Atomic {

    @available(*, deprecated, message: "rewrite: write($0, to: $1, intermediates: $2 ? .created : .required)")
    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing File.Path,
        createIntermediates: Bool
    ) throws(Error) {
        try write(bytes, to: path, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: write($0, to: $1, intermediates: $3 ? .created : .required, options: $2)"
    )
    public static func write(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: borrowing File.Path,
        options: Options,
        createIntermediates: Bool
    ) throws(Error) {
        try write(bytes, to: path, intermediates: createIntermediates ? .created : .required, options: options)
    }

    @available(*, deprecated, message: "rewrite: write($0, to: $1, intermediates: $2 ? .created : .required)")
    public static func write<S: Binary.Serializable>(
        _ value: S,
        to path: borrowing File.Path,
        createIntermediates: Bool
    ) throws(Error) {
        try write(value, to: path, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: write($0, to: $1, intermediates: $3 ? .created : .required, options: $2)"
    )
    public static func write<S: Binary.Serializable>(
        _ value: S,
        to path: borrowing File.Path,
        options: Options,
        createIntermediates: Bool
    ) throws(Error) {
        try write(value, to: path, intermediates: createIntermediates ? .created : .required, options: options)
    }

    @available(*, deprecated, message: "rewrite: free($0, to: $1, intermediates: $2 ? .created : .required)")
    @discardableResult
    public static func free(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: File.Path,
        createIntermediates: Bool
    ) throws(Error) -> File.Path {
        try free(bytes, to: path, intermediates: createIntermediates ? .created : .required)
    }

    @available(
        *,
        deprecated,
        message: "rewrite: free($0, to: $1, intermediates: $3 ? .created : .required, options: $2)"
    )
    @discardableResult
    public static func free(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: File.Path,
        options: Options,
        createIntermediates: Bool
    ) throws(Error) -> File.Path {
        try free(bytes, to: path, intermediates: createIntermediates ? .created : .required, options: options)
    }
}
