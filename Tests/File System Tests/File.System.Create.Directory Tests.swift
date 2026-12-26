import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

enum `File.System.Create.Directory Tests` {}

extension `File.System.Create.Directory Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Create.Directory Tests`.Test.Unit {

    @Test(.timeLimit(.minutes(1)))
    func `Create directory at path`() throws {
        try File.Directory.temporary { dir in
            let testDir = dir.path / "test-dir"
            try File.System.Create.Directory.create(at: testDir)

            #expect(File.System.Stat.exists(at: testDir))
            let stat = try File.System.Stat.info(at: testDir)
            #expect(stat.type == .directory)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory throws if already exists`() throws {
        try File.Directory.temporary { dir in
            let testDir = dir.path / "test-dir"
            try File.System.Create.Directory.create(at: testDir)

            #expect(throws: File.System.Create.Directory.Error.self) {
                try File.System.Create.Directory.create(at: testDir)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory throws if parent doesn't exist`() throws {
        try File.Directory.temporary { dir in
            let nonExistentPath = dir.path / "nonexistent" / "child"

            #expect(throws: File.System.Create.Directory.Error.self) {
                try File.System.Create.Directory.create(at: nonExistentPath)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory with createIntermediates`() throws {
        try File.Directory.temporary { dir in
            let nestedPath = dir.path / "a" / "b" / "c"
            try File.System.Create.Directory.create(at: nestedPath, intermediates: .created)

            #expect(File.System.Stat.exists(at: nestedPath))
            #expect(File.System.Stat.exists(at: dir.path / "a"))
            #expect(File.System.Stat.exists(at: dir.path / "a" / "b"))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory without createIntermediates fails for nested path`() throws {
        try File.Directory.temporary { dir in
            let nestedPath = dir.path / "a" / "b" / "c"

            #expect(throws: File.System.Create.Directory.Error.self) {
                try File.System.Create.Directory.create(at: nestedPath)
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory with custom permissions`() throws {
        try File.Directory.temporary { dir in
            let testDir = dir.path / "test-dir"
            let permissions: File.System.Metadata.Permissions = [
                .owner.read, .owner.write, .owner.execute,
            ]
            let options = File.System.Create.Directory.Options(permissions: permissions)
            try File.System.Create.Directory.create(at: testDir, options: options)

            #expect(File.System.Stat.exists(at: testDir))

        }
    }

    @Test
    func `Options default values`() {
        let options = File.System.Create.Directory.Options()
        #expect(options.permissions == nil)
    }

    @Test
    func `Options custom values`() {
        let permissions: File.System.Metadata.Permissions = [.owner.read, .owner.write]
        let options = File.System.Create.Directory.Options(
            permissions: permissions
        )
        #expect(options.permissions == permissions)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory variant`() throws {
        try File.Directory.temporary { dir in
            let testDir = dir.path / "test-dir"
            try File.System.Create.Directory.create(at: testDir)

            #expect(File.System.Stat.exists(at: testDir))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Create directory with options variant`() throws {
        try File.Directory.temporary { dir in
            let nestedPath = dir.path / "nested" / "dir"
            try File.System.Create.Directory.create(at: nestedPath, intermediates: .created)

            #expect(File.System.Stat.exists(at: nestedPath))
        }
    }

    @Test
    func `isAlreadyExists semantic accessor`() {
        let error = File.System.Create.Directory.Error.mkdir(.exists)
        #expect(error.isAlreadyExists)
        #expect(!error.isPermissionDenied)
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Create.Directory.Error.mkdir(.permission)
        #expect(error.isPermissionDenied)
        #expect(!error.isAlreadyExists)
    }

    @Test
    func `isParentNotFound semantic accessor`() {
        let error = File.System.Create.Directory.Error.mkdir(.notFound)
        #expect(error.isParentNotFound)
        #expect(!error.isAlreadyExists)
    }

    @Test
    func `isReadOnly semantic accessor`() {
        let error = File.System.Create.Directory.Error.mkdir(.readOnly)
        #expect(error.isReadOnly)
        #expect(!error.isAlreadyExists)
    }

    @Test
    func `isNoSpace semantic accessor`() {
        let error = File.System.Create.Directory.Error.mkdir(.noSpace)
        #expect(error.isNoSpace)
        #expect(!error.isAlreadyExists)
    }

    @Test
    func `Error description contains failure message`() {
        let error = File.System.Create.Directory.Error.mkdir(.exists)
        #expect(error.description.contains("Directory creation failed"))
    }

    @Test
    func `Errors are equatable`() {
        #expect(
            File.System.Create.Directory.Error.mkdir(.exists)
                == File.System.Create.Directory.Error.mkdir(.exists)
        )
        #expect(
            File.System.Create.Directory.Error.mkdir(.exists)
                != File.System.Create.Directory.Error.mkdir(.permission)
        )
    }
}

#if !os(Windows)

    extension `File.System.Create.Directory Tests`.Test.`Edge Case` {

        @Test(.timeLimit(.minutes(1)))
        func `a directory without a parent carries ENOENT`() throws {
            try File.Directory.temporary { dir in
                let error = #expect(throws: File.System.Create.Directory.Error.self) {
                    try File.System.Create.Directory.create(at: dir.path / "missing" / "new")
                }
                #expect(error?.code == .ENOENT)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a directory in the place of a file carries EEXIST`() throws {
            try File.Directory.temporary { dir in
                try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: dir.path / "file")
                let error = #expect(throws: File.System.Create.Directory.Error.self) {
                    try File.System.Create.Directory.create(at: dir.path / "file")
                }
                #expect(error?.code == .EEXIST)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a directory below a file carries ENOTDIR`() throws {
            try File.Directory.temporary { dir in
                try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: dir.path / "file")
                let error = #expect(throws: File.System.Create.Directory.Error.self) {
                    try File.System.Create.Directory.create(at: dir.path / "file" / "below")
                }
                #expect(error?.code == .ENOTDIR)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a directory below a file carries ENOTDIR with its intermediates too`() throws {
            try File.Directory.temporary { dir in
                let file = dir.path / "file"
                try File.System.Write.Atomic.write([Byte(bitPattern: 65)], to: file)
                for path in [file / "below", file / "far" / "below"] {
                    let error = #expect(throws: File.System.Create.Directory.Error.self) {
                        try File.System.Create.Directory.create(at: path, intermediates: .created)
                    }
                    #expect(error?.code == .ENOTDIR)
                }
                let error = #expect(throws: File.System.Create.Directory.Error.self) {
                    try File.System.Create.Directory.create(at: file, intermediates: .created)
                }
                #expect(error?.code == .EEXIST)
            }
        }
    }

#endif
