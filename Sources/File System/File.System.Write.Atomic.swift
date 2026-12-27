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
        try Self.write(bytes, toPath: copy path, options: options)
    }
}

extension File.System.Write.Atomic {

    public static func write<S: Binary.Serializable>(
        _ value: S,
        to path: borrowing File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) {
        try S.withSpan(value) {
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
                code: error.captured,
                message: "\(error)"
            )
        }
    }
}

extension File.System.Write.Atomic {

    @discardableResult
    public static func free(
        _ bytes: borrowing Swift.Span<Byte>,
        to path: File.Path,
        intermediates: File.System.Intermediates = .required,
        options: Options = Options()
    ) throws(Error) -> File.Path {
        var options = options
        options.strategy = .noClobber
        guard let folder = path.parent, let name = path.lastComponent else {
            try write(bytes, to: path, intermediates: intermediates, options: options)
            return path
        }
        var number: Cardinal = .one
        while true {
            let candidate = folder / name.numbered(number)
            do throws(Error) {
                try write(bytes, to: candidate, intermediates: intermediates, options: options)
                return candidate
            } catch  where error.isDestinationExists {
                number = number.add.saturating(.one)
            }
        }
    }
}
