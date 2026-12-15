import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

#if os(Windows)
    extension `File.System.Metadata.Permissions Tests`.Test.Unit {

        @Test(.timeLimit(.minutes(1)))
        func `Get permissions on Windows synthesizes 0o644 for a regular writable file`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                let perms = try File.System.Metadata.Permissions(at: filePath)
                #expect(perms == .default.file)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Get permissions on Windows for a directory includes execute bits`() throws {
            try File.Directory.temporary { dir in
                let subdirPath = dir.path / "subdir"
                try File.System.Create.Directory.create(at: subdirPath)

                let perms = try File.System.Metadata.Permissions(at: subdirPath)
                #expect(perms != .default.file)
                #expect(perms.contains(.owner.execute))
                #expect(perms.contains(.group.execute))
                #expect(perms.contains(.other.execute))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Get permissions on Windows for a readonly file clears owner-write`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "readonly.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                try Kernel.File.Attributes.set(
                    Kernel.File.Permissions(rawValue: 0o444),
                    at: filePath.view
                )

                let perms = try File.System.Metadata.Permissions(at: filePath)
                #expect(!perms.contains(.owner.write))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Set permissions on Windows is no-op`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                let newPerms: File.System.Metadata.Permissions = [.owner.read]
                try File.System.Metadata.Permissions.set(newPerms, at: filePath)

                let readBack = try File.System.Metadata.Permissions(at: filePath)
                #expect(readBack == .default.file)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Permissions roundtrip on Windows preserves default`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                let testCases: [File.System.Metadata.Permissions] = [
                    [.owner.read, .owner.write, .owner.execute],
                    [.group.read],
                    [.other.read, .other.write],
                    .executable,
                    .default.directory,
                ]

                for testPerms in testCases {
                    try File.System.Metadata.Permissions.set(testPerms, at: filePath)

                    let readBack = try File.System.Metadata.Permissions(at: filePath)
                    #expect(readBack == .default.file)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `File is readable after creation`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "readable.txt"
                let testData: [Byte] = ([1, 2, 3, 4, 5] as [UInt8]).map(Byte.init(bitPattern:))
                try File.System.Write.Atomic.write(testData, to: filePath)

                let readData = try File.System.Read.Full.read(from: filePath) {
                    $0.withUnsafeBytes { unsafe $0.map(Byte.init(bitPattern:)) }
                }
                #expect(readData == testData)
            }
        }

    }
#endif
