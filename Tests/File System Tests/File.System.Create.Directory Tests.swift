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

#if !os(Windows)
    extension `File.System.Create.Directory Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Create.Directory.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isAlreadyExists, \.isPermissionDenied, \.isParentNotFound, \.isReadOnly, \.isNoSpace]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.mkdir(.exists), [\.isAlreadyExists]),
                (.mkdir(.permission), [\.isPermissionDenied]),
                (.mkdir(.notFound), [\.isParentNotFound]),
                (.mkdir(.notDirectory), [\.isParentNotFound]),
                (.mkdir(.readOnly), [\.isReadOnly]),
                (.mkdir(.noSpace), [\.isNoSpace]),
                (.mkdir(.loop), []),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `each cause carries the code the kernel gave it`() {
            let codes: [(Kernel.Directory.Create.Error, Error::Error.Code)] = [
                (.notFound, .ENOENT), (.permission, .EACCES), (.exists, .EEXIST), (.notDirectory, .ENOTDIR), (.readOnly, .EROFS),
                (.noSpace, .ENOSPC), (.loop, .ELOOP), (.nameTooLong, .ENAMETOOLONG), (.platform(Error::Error(code: .EIO)), .EIO),
            ]
            for (cause, code) in codes {
                #expect(File.System.Create.Directory.Error.mkdir(cause).code == code)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a path through a folder it makes is made whole`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "new" / ".." / "beside"
                try File.System.Create.Directory.create(at: path, intermediates: .created)
                #expect(File.System.Stat.isDirectory(at: dir.path / "new"))
                #expect(File.System.Stat.isDirectory(at: dir.path / "beside"))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a link to nowhere in the place of a folder is refused`() throws {
            try File.Directory.temporary { dir in
                let link = dir.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: "nowhere")
                #expect(throws: File.System.Create.Directory.Error.mkdir(.exists)) {
                    try File.System.Create.Directory.create(at: link, intermediates: .created)
                }
                #expect(throws: File.System.Parent.Check.Error.creationFailed(path: link, underlying: .mkdir(.exists))) {
                    try File.System.Parent.Check.verify(link, intermediates: .created)
                }
            }
        }
    }
#endif
