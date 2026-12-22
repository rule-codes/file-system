public import Kernel

extension File.Directory {

    public struct Iterator: ~Copyable {
        private var _stream: Kernel.Directory.Stream?
        private let _basePath: File.Path

        private init(stream: Kernel.Directory.Stream, basePath: File.Path) {
            self._stream = stream
            self._basePath = basePath
        }

        deinit {
            _stream?.close()
        }
    }
}

extension File.Directory.Iterator {

    public static func open(
        at directory: File.Directory
    ) throws(Self.Error) -> File.Directory.Iterator {
        let stream: Kernel.Directory.Stream
        do throws(Kernel.Directory.Error) {
            stream = try Kernel.Directory.open(at: directory.path.view)
        } catch {
            throw .directory(error)
        }

        return File.Directory.Iterator(stream: stream, basePath: directory.path)
    }

    public mutating func next() throws(Self.Error) -> File.Directory.Entry? {
        guard let stream = _stream else {
            return nil
        }

        while true {
            let kernelEntry: Kernel.Directory.Entry?
            do throws(Kernel.Directory.Error) {
                kernelEntry = try stream.next()
            } catch {
                throw .directory(error)
            }

            guard let entry = kernelEntry else {
                return nil
            }

            let name = File.Name(from: entry)

            if name.isDotOrDotDot {
                continue
            }

            let entryType: File.Directory.Entry.Kind
            if let type = entry.type {
                switch type {
                case .regular:
                    entryType = .file

                case .directory:
                    entryType = .directory

                case .link(.symbolic):
                    entryType = .symbolicLink

                default:
                    entryType = .other
                }
            } else {

                let entryPath = File.Directory.Entry(name: name, parent: _basePath, type: .other).validPath
                entryType =
                    if let entryPath {
                        File.Directory.Entry.Kind(lstat: entryPath)
                    } else {
                        .other
                    }
            }

            return File.Directory.Entry(name: name, parent: _basePath, type: entryType)
        }
    }

    public consuming func close() {
        _stream?.close()
        _stream = nil
    }

}

extension File.Directory.Iterator.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .directory(let error):
            return "Directory iteration failed: \(error)"
        }
    }
}
