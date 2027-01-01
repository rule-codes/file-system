#if canImport(Darwin) || os(Linux)
    import File_System_Test_Support
    import Kernel
    import Kernel_File
    import Standard_Library_Extensions_Test_Support
    import Testing

    import File_System

    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Musl)
        import Musl
    #endif

    @Suite struct `File.System.Metadata.Immutability Tests` {}

    extension `File.System.Metadata.Immutability Tests` {
        @Test
        func `an ordinary file is not immutable`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "letter.txt"
                let empty: [Byte] = []
                try File.System.Write.Atomic.write(empty.span, to: filePath)

                #expect(try !File.System.Metadata.Immutability.isSet(at: filePath))
                #expect(try !File.System.Metadata.Immutability.isSet(at: filePath, links: .unfollowed))
            }
        }

        @Test
        func `a missing file is not found`() {
            let filePath = File.Path("/nonexistent-immutability/letter.txt")

            #expect(throws: File.System.Metadata.Immutability.Error.notFound) {
                _ = try File.System.Metadata.Immutability.isSet(at: filePath)
            }
        }

        #if !canImport(Darwin)
            private static func mark(_ path: File.Path, isImmutable: Bool) -> Bool {
                let get: UInt = 0x8008_6601
                let set: UInt = 0x4008_6602
                let immutable: CInt = 0x10
                let descriptor = unsafe open(Swift.String(path), O_RDONLY)
                guard descriptor >= 0 else { return false }
                defer { close(descriptor) }
                var flags: CInt = 0
                guard unsafe ioctl(descriptor, .init(truncatingIfNeeded: get), &flags) == 0 else { return false }
                flags = isImmutable ? flags | immutable : flags & ~immutable
                return unsafe ioctl(descriptor, .init(truncatingIfNeeded: set), &flags) == 0
            }

            @Test(.hang)
            func `a file marked immutable is told as such, and a link to it only when followed`() throws {
                let isMarked = try File.Directory.temporary { dir in
                    let file = dir.path / "file"
                    let link = dir.path / "link"
                    try File.System.Write.Atomic.write([Byte](utf8: "text"), to: file)
                    try File.System.Link.Symbolic.create(at: link, pointingTo: "file")
                    guard Self.mark(file, isImmutable: true) else { return false }
                    defer { #expect(Self.mark(file, isImmutable: false)) }
                    #expect(try File.System.Metadata.Immutability.isSet(at: file))
                    #expect(try File.System.Metadata.Immutability.isSet(at: link))
                    #expect(try !File.System.Metadata.Immutability.isSet(at: link, links: .unfollowed))
                    return true
                }
                if !isMarked { try Test.cancel("this user or this file system cannot mark a file immutable") }
            }
        #endif

        #if canImport(Darwin)
            @Test
            func `an immutable file refuses a write and a delete until it is released`() throws {
                try File.Directory.temporary { dir in
                    let filePath = dir.path / "letter.txt"
                    let empty: [Byte] = []
                    try File.System.Write.Atomic.write(empty.span, to: filePath)
                    let value = [Byte](utf8: "more")

                    try File.System.Metadata.Immutability.set(at: filePath)
                    defer { release(filePath) }

                    #expect(try File.System.Metadata.Immutability.isSet(at: filePath))
                    #expect(throws: File.System.Write.Append.Error.self) {
                        try File.System.Write.Append.append(value.span, to: filePath)
                    }
                    let deletion = #expect(throws: File.System.Delete.Error.self) {
                        try File.System.Delete.delete(at: filePath)
                    }
                    #expect(deletion?.isPermissionDenied == true)

                    try File.System.Metadata.Immutability.remove(at: filePath)

                    #expect(try !File.System.Metadata.Immutability.isSet(at: filePath))
                    try File.System.Write.Append.append(value.span, to: filePath)
                    try File.System.Delete.delete(at: filePath)
                }
            }

            @Test
            func `a link is locked apart from its target`() throws {
                try File.Directory.temporary { dir in
                    let filePath = dir.path / "letter.txt"
                    let linkPath = dir.path / "link"
                    let empty: [Byte] = []
                    try File.System.Write.Atomic.write(empty.span, to: filePath)
                    try File.System.Link.Symbolic.create(at: linkPath, pointingTo: filePath)

                    try File.System.Metadata.Immutability.set(at: linkPath, links: .unfollowed)
                    defer { release(linkPath) }

                    #expect(try File.System.Metadata.Immutability.isSet(at: linkPath, links: .unfollowed))
                    #expect(try !File.System.Metadata.Immutability.isSet(at: filePath))
                }
            }
        #endif
    }

    #if canImport(Darwin)
        private func release(_ path: File.Path) {
            do throws(File.System.Metadata.Immutability.Error) {
                try File.System.Metadata.Immutability.remove(at: path, links: .unfollowed)
            } catch {
                #expect(error == .notFound)
            }
        }
    #endif
#endif
