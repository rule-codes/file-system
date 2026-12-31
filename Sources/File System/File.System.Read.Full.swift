import Binary
import Either
public import Kernel
import Kernel_File

extension File.System.Read {

    public enum Full {}
}

extension File.System.Read.Full {

    public static func read<R, E: Swift.Error>(
        from path: borrowing File.Path,
        body: (Swift.Span<Byte>) throws(E) -> R
    ) throws(Either<File.System.Read.Full.Error, E>) -> R {

        let contents: [Byte]
        do throws(File.System.Read.Full.Error) {
            contents = try bytes(at: path)
        } catch {
            throw .left(error)
        }

        do throws(E) {
            return try body(contents.span)
        } catch {
            throw .right(error)
        }
    }

    public static func bytes(at path: borrowing File.Path) throws(Error) -> [Byte] {

        var descriptor: Kernel.Descriptor = .invalid
        do throws(Kernel.File.Open.Error) {
            descriptor = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: Kernel.File.Permissions(rawValue: 0), options: [.execClose])
        } catch {
            if case .platform = error {
                let found: Kernel.File.Stats?
                do throws(Kernel.File.Stats.Error) {
                    found = try Kernel.File.Stats.get(path: path.view)
                } catch {
                    found = nil
                }
                if case .directory = found?.type {
                    throw .isDirectory(copy path)
                }
            }
            throw .open(error)
        }

        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try Kernel.File.Stats.get(descriptor: descriptor)
        } catch {
            throw .stat(error)
        }

        if case .directory = stats.type {
            throw .isDirectory(copy path)
        }

        do throws(Kernel.IO.Read.Error) {
            return try File.System.Read.contents(of: descriptor, expecting: Int(clamping: stats.size.underlying))
        } catch {
            throw .read(error)
        }
    }
}

extension File.System.Read.Full.Error: CustomStringConvertible {
    public var description: Swift.String {
        switch self {
        case .open(let error):
            return "Open failed: \(error)"

        case .stat(let error):
            return "Stat failed: \(error)"

        case .read(let error):
            return "Read failed: \(error)"

        case .isDirectory(let path):
            return Swift.String("Is a directory: ", followedBy: path)
        }
    }
}
