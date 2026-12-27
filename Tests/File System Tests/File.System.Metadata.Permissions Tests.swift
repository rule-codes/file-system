import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

enum `File.System.Metadata.Permissions Tests` {}

extension `File.System.Metadata.Permissions Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Metadata.Permissions Tests`.Test.Unit {

    @Test
    func `Owner permission values`() {
        #expect(File.System.Metadata.Permissions.owner.read.rawValue == 0o400)
        #expect(File.System.Metadata.Permissions.owner.write.rawValue == 0o200)
        #expect(File.System.Metadata.Permissions.owner.execute.rawValue == 0o100)
    }

    @Test
    func `Group permission values`() {
        #expect(File.System.Metadata.Permissions.group.read.rawValue == 0o040)
        #expect(File.System.Metadata.Permissions.group.write.rawValue == 0o020)
        #expect(File.System.Metadata.Permissions.group.execute.rawValue == 0o010)
    }

    @Test
    func `Other permission values`() {
        #expect(File.System.Metadata.Permissions.other.read.rawValue == 0o004)
        #expect(File.System.Metadata.Permissions.other.write.rawValue == 0o002)
        #expect(File.System.Metadata.Permissions.other.execute.rawValue == 0o001)
    }

    @Test
    func `Special bit values`() {
        #expect(File.System.Metadata.Permissions.setuid.rawValue == 0o4000)
        #expect(File.System.Metadata.Permissions.setgid.rawValue == 0o2000)
        #expect(File.System.Metadata.Permissions.sticky.rawValue == 0o1000)
    }

    @Test
    func `Combined permission values`() {
        let ownerAll = File.System.Metadata.Permissions.owner.all
        #expect(ownerAll.contains(.owner.read))
        #expect(ownerAll.contains(.owner.write))
        #expect(ownerAll.contains(.owner.execute))

        let groupAll = File.System.Metadata.Permissions.group.all
        #expect(groupAll.contains(.group.read))
        #expect(groupAll.contains(.group.write))
        #expect(groupAll.contains(.group.execute))

        let otherAll = File.System.Metadata.Permissions.other.all
        #expect(otherAll.contains(.other.read))
        #expect(otherAll.contains(.other.write))
        #expect(otherAll.contains(.other.execute))
    }

    @Test
    func `Default file permissions (644)`() {
        let defaultFile = File.System.Metadata.Permissions.default.file
        #expect(defaultFile.contains(.owner.read))
        #expect(defaultFile.contains(.owner.write))
        #expect(!defaultFile.contains(.owner.execute))
        #expect(defaultFile.contains(.group.read))
        #expect(!defaultFile.contains(.group.write))
        #expect(defaultFile.contains(.other.read))
        #expect(!defaultFile.contains(.other.write))
    }

    @Test
    func `Default directory permissions (755)`() {
        let defaultDir = File.System.Metadata.Permissions.default.directory
        #expect(defaultDir.contains(.owner.read))
        #expect(defaultDir.contains(.owner.write))
        #expect(defaultDir.contains(.owner.execute))
        #expect(defaultDir.contains(.group.read))
        #expect(defaultDir.contains(.group.execute))
        #expect(defaultDir.contains(.other.read))
        #expect(defaultDir.contains(.other.execute))
    }

    @Test(.timeLimit(.minutes(1)))
    func `Get permissions of file`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            try File.System.Write.Atomic.write([], to: filePath)

            let perms = try File.System.Metadata.Permissions(at: filePath)

            #expect(perms.rawValue != 0)
        }
    }

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `Set permissions of file`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                let newPerms: File.System.Metadata.Permissions = [
                    .owner.read, .owner.write, .group.read,
                ]

                try File.System.Metadata.Permissions.set(newPerms, at: filePath)

                let readBack = try File.System.Metadata.Permissions(at: filePath)
                #expect(readBack.contains(.owner.read))
                #expect(readBack.contains(.owner.write))
                #expect(readBack.contains(.group.read))
                #expect(!readBack.contains(.group.write))
                #expect(!readBack.contains(.other.read))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Permissions roundtrip`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                try File.System.Write.Atomic.write([], to: filePath)

                let testPerms: File.System.Metadata.Permissions = [
                    .owner.read, .owner.write, .owner.execute,
                    .group.read,
                    .other.read,
                ]

                try File.System.Metadata.Permissions.set(testPerms, at: filePath)
                let readBack = try File.System.Metadata.Permissions(at: filePath)

                #expect(readBack.contains(.owner.read))
                #expect(readBack.contains(.owner.write))
                #expect(readBack.contains(.owner.execute))
                #expect(readBack.contains(.group.read))
                #expect(!readBack.contains(.group.write))
                #expect(readBack.contains(.other.read))
                #expect(!readBack.contains(.other.write))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Get permissions of non-existent file throws error with isNotFound`() throws {
            try File.Directory.temporary { dir in
                let nonExistent = try dir.path.appending("non-existent-\(Int.random(in: (0..<Int.max))).tmp")

                do throws(File.System.Metadata.Permissions.Error) {
                    _ = try File.System.Metadata.Permissions(at: nonExistent)
                    Issue.record("Expected error for non-existent file")
                } catch {
                    #expect(error.isNotFound)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Set permissions of non-existent file throws error with isNotFound`() throws {
            try File.Directory.temporary { dir in
                let nonExistent = try dir.path.appending("non-existent-\(Int.random(in: (0..<Int.max))).tmp")

                do throws(File.System.Metadata.Permissions.Error) {
                    try File.System.Metadata.Permissions.set(.default.file, at: nonExistent)
                    Issue.record("Expected error for non-existent file")
                } catch {
                    #expect(error.isNotFound)
                }
            }
        }
    #endif

    @Test
    func `isNotFound semantic accessor for chmod error`() {
        let error = File.System.Metadata.Permissions.Error.chmod(.path(.notFound))
        #expect(error.isNotFound)
        #expect(!error.isPermissionDenied)
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Metadata.Permissions.Error.chmod(.permission(.forbidden))
        #expect(error.isPermissionDenied)
        #expect(!error.isNotFound)
    }

    @Test
    func `isReadOnly semantic accessor`() {
        let error = File.System.Metadata.Permissions.Error.chmod(.permission(.readOnlyFilesystem))
        #expect(error.isReadOnly)
        #expect(!error.isPermissionDenied)
    }

    @Test
    func `Permissions OptionSet union`() {
        let perms1: File.System.Metadata.Permissions = [.owner.read]
        let perms2: File.System.Metadata.Permissions = [.owner.write]
        let union = perms1.union(perms2)

        #expect(union.contains(.owner.read))
        #expect(union.contains(.owner.write))
    }

    @Test
    func `Permissions OptionSet intersection`() {
        let perms1: File.System.Metadata.Permissions = [.owner.read, .owner.write]
        let perms2: File.System.Metadata.Permissions = [.owner.write, .owner.execute]
        let intersection = perms1.intersection(perms2)

        #expect(!intersection.contains(.owner.read))
        #expect(intersection.contains(.owner.write))
        #expect(!intersection.contains(.owner.execute))
    }

    @Test
    func `Permissions isEmpty`() {
        let empty: File.System.Metadata.Permissions = []
        let notEmpty: File.System.Metadata.Permissions = [.owner.read]

        #expect(empty.isEmpty)
        #expect(!notEmpty.isEmpty)
    }

    @Test
    func `Executable permissions (755)`() {
        let executable = File.System.Metadata.Permissions.executable
        #expect(executable.contains(.owner.read))
        #expect(executable.contains(.owner.write))
        #expect(executable.contains(.owner.execute))
        #expect(executable.contains(.group.read))
        #expect(executable.contains(.group.execute))
        #expect(executable.contains(.other.read))
        #expect(executable.contains(.other.execute))
        #expect(!executable.contains(.group.write))
        #expect(!executable.contains(.other.write))
    }

    @Test
    func `Binary.Serializable - serialize produces correct bytes`() {
        var buffer: [Byte] = []
        File.System.Metadata.Permissions.serialize([.setuid, .owner.all, .group.read], into: &buffer)

        #expect(buffer == [0xE0, 0x09].map(Byte.init(bitPattern:)))
    }

    @Test(.timeLimit(.minutes(1)))
    func `Permissions is Sendable`() async {
        let perms: File.System.Metadata.Permissions = [.owner.read, .owner.write]

        let result = await Task {
            perms
        }.value

        #expect(result == perms)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Error is Sendable`() async {
        let error = File.System.Metadata.Permissions.Error.chmod(.path(.notFound))

        let result = await Task {
            error
        }.value

        #expect(result.isNotFound)
    }

    @Test
    func `setuid with executable`() {
        let perms: File.System.Metadata.Permissions = [.setuid, .owner.execute]
        #expect(perms.contains(.setuid))
        #expect(perms.contains(.owner.execute))
        #expect(perms.rawValue == 0o4100)
    }

    @Test
    func `setgid with group execute`() {
        let perms: File.System.Metadata.Permissions = [.setgid, .group.execute]
        #expect(perms.contains(.setgid))
        #expect(perms.contains(.group.execute))
        #expect(perms.rawValue == 0o2010)
    }

    @Test
    func `sticky bit with other execute`() {
        let perms: File.System.Metadata.Permissions = [.sticky, .other.execute]
        #expect(perms.contains(.sticky))
        #expect(perms.contains(.other.execute))
        #expect(perms.rawValue == 0o1001)
    }

    @Test
    func `all special bits combined`() {
        let perms: File.System.Metadata.Permissions = [.setuid, .setgid, .sticky]
        #expect(perms.rawValue == 0o7000)
    }

    @Test
    func `common permission patterns`() {

        let all: File.System.Metadata.Permissions = [.owner.all, .group.all, .other.all]
        #expect(all.rawValue == 0o777)

        let file: File.System.Metadata.Permissions = [
            .owner.read, .owner.write, .group.read, .other.read,
        ]
        #expect(file.rawValue == 0o644)

        let dir: File.System.Metadata.Permissions = [
            .owner.all, .group.read, .group.execute, .other.read, .other.execute,
        ]
        #expect(dir.rawValue == 0o755)

        let privateFile: File.System.Metadata.Permissions = [.owner.read, .owner.write]
        #expect(privateFile.rawValue == 0o600)

        let privateDir: File.System.Metadata.Permissions = [.owner.all]
        #expect(privateDir.rawValue == 0o700)
    }

    @Test
    func `rawValue init and access`() {
        let perms = File.System.Metadata.Permissions(rawValue: 0o755)
        #expect(perms.contains(.owner.read))
        #expect(perms.contains(.owner.write))
        #expect(perms.contains(.owner.execute))
        #expect(perms.contains(.group.read))
        #expect(perms.contains(.group.execute))
        #expect(perms.contains(.other.read))
        #expect(perms.contains(.other.execute))
    }

    @Test
    func `symmetric difference`() {
        let perms1: File.System.Metadata.Permissions = [.owner.read, .owner.write]
        let perms2: File.System.Metadata.Permissions = [.owner.write, .owner.execute]
        let diff = perms1.symmetricDifference(perms2)

        #expect(diff.contains(.owner.read))
        #expect(!diff.contains(.owner.write))
        #expect(diff.contains(.owner.execute))
    }

    @Test
    func `insert and remove`() {
        var perms: File.System.Metadata.Permissions = [.owner.read]
        perms.insert(.owner.write)
        #expect(perms.contains(.owner.write))

        perms.remove(.owner.read)
        #expect(!perms.contains(.owner.read))
    }
}

#if !os(Windows)
    extension `File.System.Metadata.Permissions Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Metadata.Permissions.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isNotFound, \.isPermissionDenied, \.isReadOnly]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.stat(.platform(Error::Error(code: .ENOENT))), [\.isNotFound]),
                (.stat(.platform(Error::Error(code: .EACCES))), [\.isPermissionDenied]),
                (.stat(.platform(Error::Error(code: .EIO))), []),
                (.chmod(.path(.notFound)), [\.isNotFound]),
                (.chmod(.path(.loop)), []),
                (.chmod(.permission(.forbidden)), [\.isPermissionDenied]),
                (.chmod(.permission(.notPermitted)), [\.isPermissionDenied]),
                (.chmod(.permission(.readOnlyFilesystem)), [\.isReadOnly]),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `each description names the step and its cause`() {
            let cause = Error::Error(code: .EIO)
            #expect("\(File.System.Metadata.Permissions.Error.stat(.platform(cause)))" == "Stat failed: \(cause)")
            #expect("\(File.System.Metadata.Permissions.Error.chmod(.platform(cause)))" == "Chmod failed: \(Kernel.File.Attributes.Error.platform(cause))")
        }
    }
#endif
