import Kernel
import Kernel_File
internal import String

extension File.System {
    public enum Write {}
}

extension File.System.Write {
    private static let currentDirectory: File.Path = "."

    internal static func resolvePaths(
        _ path: File.Path
    ) -> (resolved: File.Path, parent: File.Path) {
        (path, path.parent ?? Self.currentDirectory)
    }
}

extension File.System.Write {
    internal static func absence(of path: File.Path) -> Error::Error.Code? {
        do throws(Kernel.File.Stats.Error) {
            _ = try Kernel.File.Stats.lget(path: path.view)
            return nil
        } catch {
            return .captured()
        }
    }

    internal static func permissionsHolder(_ path: File.Path) -> Kernel.File.Stats? {
        let stats: Kernel.File.Stats
        do throws(Kernel.File.Stats.Error) {
            stats = try Kernel.File.Stats.lget(path: path.view)
        } catch {
            return nil
        }
        if case .link = stats.type { return nil }
        return stats
    }

    internal static func fileExists(_ path: File.Path) -> Bool {
        absence(of: path) == nil
    }
}

extension File.System.Write {

    internal static func component(
        _ lead: Swift.String,
        _ name: File.Path.Component? = nil,
        _ middle: Swift.String = "",
        _ number: Swift.String = "",
        random count: Int,
        _ tail: Swift.String
    ) throws(Self.Error) -> File.Path.Component {
        precondition(count <= 16)
        var bytes = InlineArray<16, UInt8>(repeating: 0)
        do throws(Random.Error) {
            var span = bytes.mutableSpan
            var raw = span.mutableBytes
            try Random.fill(&raw)
        } catch {
            let code: Error::Error.Code
            switch error {
            case .systemError(let number):
                #if os(Windows)
                    code = .win32(UInt32(bitPattern: number))
                #else
                    code = .posix(number)
                #endif

            case .entropyNotReady:
                code = .io
            }
            throw .random(code: code, "CSPRNG syscall failed: \(error)")
        }

        #if os(Windows)
            let (first, third, fourth, last) = (lead.utf16, middle.utf16, number.utf16, tail.utf16)
        #else
            let (first, third, fourth, last) = (lead.utf8, middle.utf8, number.utf8, tail.utf8)
        #endif
        let around = first.count + third.count + fourth.count + 2 * count + last.count
        let taken = name.map { Self.prefix(of: $0, fitting: 255 - around) } ?? 0
        let total = around + taken

        return withUnsafeTemporaryAllocation(of: Path::Path.Char.self, capacity: total) { buffer in
            var end = 0
            func put(_ unit: Path::Path.Char) {
                unsafe buffer.initializeElement(at: end, to: unit)
                end += 1
            }
            for unit in first { put(unit) }
            if let name {
                unsafe name.view.withUnsafePointer { start in
                    for index in 0..<taken { put(unsafe start[index]) }
                }
            }
            for unit in third { put(unit) }
            for unit in fourth { put(unit) }
            for index in 0..<count {
                let byte = bytes[index]
                for digit in [byte >> 4, byte & 0x0F] as InlineArray<2, UInt8> {
                    put(Path::Path.Char(digit < 10 ? UInt8(ascii: "0") + digit : UInt8(ascii: "a") + digit - 10))
                }
            }
            for unit in last { put(unit) }
            return File.Path.Component(unchecked: unsafe Swift.Span(_unsafeElements: buffer))
        }
    }
}

extension File.System.Write {

    private static func prefix(of name: File.Path.Component, fitting room: Int) -> Int {
        guard name.count > room else { return name.count }

        var end = max(room, 0)
        unsafe name.view.withUnsafePointer { start in
            #if os(Windows)
                while end > 0, unsafe start[end] & 0xFC00 == 0xDC00 { end -= 1 }
            #else
                while end > 0, unsafe start[end] & 0xC0 == 0x80 { end -= 1 }
            #endif
        }
        return end
    }

    internal static func writeAll(
        _ span: borrowing Swift.Span<Byte>,
        to fd: borrowing Kernel.Descriptor
    ) throws(Self.Error) {
        let total = span.count
        if total == 0 { return }

        var written = 0

        try span.withUnsafeBytes { buffer throws(Self.Error) in
            while written < total {
                let slice = unsafe UnsafeRawBufferPointer(rebasing: buffer[written...])

                do {
                    let rc = Int(clamping: unsafe try Kernel.IO.Write.write(fd, from: slice))
                    if rc > 0 {
                        written += rc
                        continue
                    }
                    if rc == 0 {
                        throw Self.Error.write(
                            written: written,
                            expected: total,
                            code: .io,
                            "write returned 0"
                        )
                    }
                } catch let error as Kernel.IO.Write.Error {
                    let code = Error::Error.Code.captured()
                    if case .blocking(.wouldBlock) = error { continue }
                    throw Self.Error.write(
                        written: written,
                        expected: total,
                        code: code,
                        "write failed: \(error)"
                    )
                } catch let error as Self.Error {
                    throw error
                } catch {
                    let code = Error::Error.Code.captured()
                    throw Self.Error.write(
                        written: written,
                        expected: total,
                        code: code,
                        "write failed: \(error)"
                    )
                }
            }
        }
    }
}

extension File.System.Write {

    internal static func syncFile(
        _ fd: borrowing Kernel.Descriptor,
        durability: File.System.Write.Durability
    ) throws(Self.Error) {
        switch durability {
        case .full:
            do throws(Kernel.File.Flush.Error) {
                try Kernel.File.Flush.flush(fd)
            } catch {
                throw .sync(code: .captured(), "fsync failed: \(error)")
            }

        case .dataOnly:
            do throws(Kernel.File.Flush.Error) {
                try Kernel.File.Flush.data(fd)
            } catch {
                throw .sync(code: .captured(), "data sync failed: \(error)")
            }

        case .none:
            break
        }
    }

    internal static func closeFile(
        _ fd: consuming Kernel.Descriptor
    ) throws(Self.Error) {
        do throws(Kernel.Close.Error) {
            try Kernel.Close.close(fd)
        } catch {
            throw .close(code: .captured(), "close failed: \(error)")
        }
    }
}

extension File.System.Write {

    internal static func atomicRename(
        from source: File.Path,
        to dest: File.Path
    ) throws(Self.Error) {
        do throws(Kernel.File.Move.Error) {
            try Kernel.File.Move.move(from: source.view, to: dest.view)
        } catch {
            throw .rename(from: source, to: dest, code: .captured(), "\(error)")
        }
    }

    internal static func atomicRenameNoClobber(
        from source: File.Path,
        to dest: File.Path
    ) throws(Self.Error) {
        do throws(Kernel.File.Move.Error) {
            try Kernel.File.Move.exclusive(from: source.view, to: dest.view)
        } catch {
            let code = Error::Error.Code.captured()
            if case .exists = error {
                throw .exists(path: dest)
            }
            throw .rename(from: source, to: dest, code: code, "\(error)")
        }
    }

    internal static func syncDirectory(
        _ path: File.Path
    ) throws(Self.Error) {
        #if os(Windows)
            _ = path
        #else
            let fd: Kernel.Descriptor
            do throws(Kernel.File.Open.Error) {
                fd = try Kernel.File.Open.open(path: path.view, mode: .read, permissions: .none, options: [.execClose])
            } catch {
                throw .directory(
                    path: path,
                    code: .captured(),
                    "fsync directory failed: \(error)"
                )
            }
            do throws(Kernel.File.Flush.Error) {
                try Kernel.File.Flush.flush(fd)
            } catch {
                throw .directory(
                    path: path,
                    code: .captured(),
                    "fsync directory failed: \(error)"
                )
            }
        #endif
    }
}
