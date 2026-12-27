import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Tagged
import Testing

@testable import File_System

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#endif

enum `File.System.Metadata.Ownership Tests` {}

extension `File.System.Metadata.Ownership Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Metadata.Ownership Tests`.Test.Unit {

    @Test
    func `Ownership initialization`() {
        let ownership = File.System.Metadata.Ownership(uid: 501, gid: 20)

        #expect(ownership.uid == 501)
        #expect(ownership.gid == 20)
    }

    #if os(macOS) || os(Linux)
        @Test(.timeLimit(.minutes(1)))
        func `Get ownership of file`() throws {
            try File.Directory.temporary { dir in
                let filePath = dir.path / "test.txt"
                let empty: [Byte] = []
                try File.System.Write.Atomic.write(empty.span, to: filePath)

                let ownership = try File.System.Metadata.Ownership(at: filePath)

                #expect(ownership.uid.underlying == getuid())

                var statBuf = stat()
                _ = unsafe stat(Swift.String(filePath), &statBuf)
                #expect(ownership.gid.underlying == statBuf.st_gid)
            }
        }

        @Test
        func `Get ownership of system file`() throws {

            let filePath = File.Path("/etc/passwd")
            let ownership = try File.System.Metadata.Ownership(at: filePath)

            #expect(ownership.uid == 0)
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `Set ownership to same owner succeeds`() throws {
        try File.Directory.temporary { dir in
            let filePath = dir.path / "test.txt"
            let empty: [Byte] = []
            try File.System.Write.Atomic.write(empty.span, to: filePath)

            let currentOwnership = try File.System.Metadata.Ownership(at: filePath)

            try File.System.Metadata.Ownership.set(currentOwnership, at: filePath)

            let afterSet = try File.System.Metadata.Ownership(at: filePath)
            #expect(afterSet.uid == currentOwnership.uid)
            #expect(afterSet.gid == currentOwnership.gid)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Get ownership of non-existent file throws error with isNotFound`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "non-existent.txt"

            do throws(File.System.Metadata.Ownership.Error) {
                _ = try File.System.Metadata.Ownership(at: path)
                Issue.record("Expected error for non-existent file")
            } catch {
                #expect(error.isNotFound)
            }
        }
    }

    #if !os(Windows)

        @Test(.timeLimit(.minutes(1)))
        func `Set ownership of non-existent file throws error with isNotFound`() throws {
            try File.Directory.temporary { dir in
                let path = dir.path / "non-existent.txt"

                let ownership = File.System.Metadata.Ownership(uid: 0, gid: 0)

                do throws(File.System.Metadata.Ownership.Error) {
                    try File.System.Metadata.Ownership.set(ownership, at: path)
                    Issue.record("Expected error for non-existent file")
                } catch {
                    #expect(error.isNotFound)
                }
            }
        }
    #endif

    @Test
    func `isNotFound semantic accessor for stat error`() {

        let error = File.System.Metadata.Ownership.Error.chown(.path(.notFound))
        #expect(error.isNotFound)
        #expect(!error.isPermissionDenied)
    }

    @Test
    func `isPermissionDenied semantic accessor`() {
        let error = File.System.Metadata.Ownership.Error.chown(.permission(.forbidden))
        #expect(error.isPermissionDenied)
        #expect(!error.isNotFound)
    }

    @Test
    func `isReadOnly semantic accessor`() {
        let error = File.System.Metadata.Ownership.Error.chown(.permission(.readOnlyFilesystem))
        #expect(error.isReadOnly)
        #expect(!error.isPermissionDenied)
    }

    @Test(.hang)
    func `Ownership is written as the user and then the group, each lowest byte first`() {
        var buffer: [Byte] = []
        File.System.Metadata.Ownership.serialize(.init(uid: 0x0102_0304, gid: 5), into: &buffer)
        #expect(buffer == [4, 3, 2, 1, 5, 0, 0, 0].map(Byte.init(bitPattern:)))
    }

    @Test
    func `Ownership is equatable`() {
        let ownership1 = File.System.Metadata.Ownership(uid: 501, gid: 20)
        let ownership2 = File.System.Metadata.Ownership(uid: 501, gid: 20)
        let ownership3 = File.System.Metadata.Ownership(uid: 502, gid: 20)

        #expect(ownership1 == ownership2)
        #expect(ownership1 != ownership3)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Ownership is sendable`() async {
        let ownership = File.System.Metadata.Ownership(uid: 501, gid: 20)

        await Task {
            #expect(ownership.uid == 501)
            #expect(ownership.gid == 20)
        }.value
    }
}

#if !os(Windows)
    extension `File.System.Metadata.Ownership Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Metadata.Ownership.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isNotFound, \.isPermissionDenied, \.isReadOnly]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.stat(.platform(Error::Error(code: .ENOENT))), [\.isNotFound]),
                (.stat(.platform(Error::Error(code: .EACCES))), [\.isPermissionDenied]),
                (.stat(.platform(Error::Error(code: .EIO))), []),
                (.chown(.path(.notFound)), [\.isNotFound]),
                (.chown(.path(.loop)), []),
                (.chown(.permission(.forbidden)), [\.isPermissionDenied]),
                (.chown(.permission(.notPermitted)), [\.isPermissionDenied]),
                (.chown(.permission(.readOnlyFilesystem)), [\.isReadOnly]),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `each description names the step and its cause`() {
            let cause = Error::Error(code: .EIO)
            #expect("\(File.System.Metadata.Ownership.Error.stat(.platform(cause)))" == "Stat failed: \(cause)")
            #expect("\(File.System.Metadata.Ownership.Error.chown(.platform(cause)))" == "Chown failed: \(Kernel.File.Chown.Error.platform(cause))")
        }
    }
#endif
