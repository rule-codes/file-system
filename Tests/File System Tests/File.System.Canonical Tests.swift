import File_System_Test_Support
import Kernel
import String
import Testing

@testable import File_System

enum `File.System.Canonical Tests` {}

extension `File.System.Canonical Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `File.System.Canonical Tests`.Test.Unit {
    @Test(.timeLimit(.minutes(1)))
    func `Resolve existing directory`() throws {
        try File.Directory.temporary { directory in
            let resolved = try File.System.Canonical.resolve(directory.path)
            #expect(try File.System.same(resolved, directory.path))
        }
    }

    #if !os(Windows)
        @Test(.timeLimit(.minutes(1)))
        func `Resolve symbolic link target`() throws {
            try File.Directory.temporary { directory in
                let target = directory.path / "target"
                try File.System.Create.Directory.create(at: target)

                let link = directory.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: target)

                let resolved = try File.System.Canonical.resolve(link)
                #expect(try File.System.same(resolved, target))
            }
        }

        #if os(Linux) || os(Android)
            @Test(.timeLimit(.minutes(1)))
            func `Resolve preserves native path code units`() throws {
                try File.Directory.temporary { directory in
                    let bytes: [File.Path.Char] = [0xFF]
                    let component = File.Path(bytes.span)
                    let target = directory.path / component
                    try File.System.Create.Directory.create(at: target)

                    let resolved = try File.System.Canonical.resolve(target)
                    #expect(try File.System.same(resolved, target))
                    #expect(resolved.components.last == component.components.last)
                }
            }
        #endif

        @Test(.timeLimit(.minutes(1)))
        func `Resolve represents a physical target with a control character`() throws {
            try File.Directory.temporary { directory in
                var rawTarget: [File.Path.Char] = []
                rawTarget.reserveCapacity(directory.path.count + 3)
                for index in directory.path.content.indices {
                    rawTarget.append(directory.path.content[index])
                }
                rawTarget.append(0x2F)
                rawTarget.append(0x01)
                rawTarget.append(0)

                try rawTarget.withUnsafeBufferPointer {
                    pointer throws(Kernel.Directory.Create.Error) in
                    let path = unsafe Path.Borrowed(pointer.baseAddress!, count: Cardinal(UInt(pointer.endIndex - 1)))
                    try Kernel.Directory.Create.create(path)
                }
                defer {
                    try? rawTarget.withUnsafeBufferPointer {
                        pointer throws(Kernel.Directory.Remove.Error) in
                        let path = unsafe Path.Borrowed(pointer.baseAddress!, count: Cardinal(UInt(pointer.endIndex - 1)))
                        try Kernel.Directory.Remove.remove(path)
                    }
                }

                let link = directory.path / "link"
                try rawTarget.withUnsafeBufferPointer {
                    targetPointer throws(Kernel.Link.Symbolic.Error) in
                    let target = unsafe Path.Borrowed(targetPointer.baseAddress!, count: Cardinal(UInt(targetPointer.endIndex - 1)))
                    try Kernel.Link.Symbolic.create(target: target, at: link.view)
                }
                defer { try? File.System.Delete.delete(at: link) }

                let resolved = try File.System.Canonical.resolve(link)
                #expect(resolved.string.utf8.last == 0x01)
            }
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `Resolve nonexistent path reports not found`() throws {
        try File.Directory.temporary { directory in
            let nonexistent = directory.path / "nonexistent"

            do throws(File.System.Canonical.Error) {
                _ = try File.System.Canonical.resolve(nonexistent)
                Issue.record("Expected nonexistent path to fail resolution")
            } catch {
                #expect(error == .resolution(.path(.notFound)))
                #expect(error.isNotFound)
            }
        }
    }
}

#if !os(Windows)
    extension `File.System.Canonical Tests`.Test.`Edge Case` {
        @Test(.timeLimit(.minutes(1)))
        func `Resolve symbolic link loop reports loop`() throws {
            try File.Directory.temporary { directory in
                let first = directory.path / "first"
                let second = directory.path / "second"
                try File.System.Link.Symbolic.create(at: first, pointingTo: second)
                try File.System.Link.Symbolic.create(at: second, pointingTo: first)

                do throws(File.System.Canonical.Error) {
                    _ = try File.System.Canonical.resolve(first)
                    Issue.record("Expected symbolic-link loop to fail resolution")
                } catch {
                    #expect(error == .resolution(.path(.loop)))
                    #expect(error.isLoop)
                }
            }
        }
    }
#endif

#if !os(Windows)
    extension `File.System.Canonical Tests`.Test.Unit {
        @Test
        func `each cause answers only its own questions`() {
            typealias Failure = File.System.Canonical.Error
            let questions: [KeyPath<Failure, Bool>] = [\.isNotFound, \.isLoop]
            let answers: [(Failure, [KeyPath<Failure, Bool>])] = [
                (.resolution(.path(.notFound)), [\.isNotFound]),
                (.resolution(.path(.loop)), [\.isLoop]),
                (.resolution(.platform(Error::Error(code: .EIO))), []),
            ]
            for (error, expected) in answers {
                #expect(questions.filter { error[keyPath: $0] } == expected, "\(error)")
            }
        }

        @Test
        func `the description of another failure names its cause`() {
            let cause = Path::Path.Canonical.Error.platform(Error::Error(code: .EIO))
            #expect("\(File.System.Canonical.Error.resolution(cause))" == "Path canonicalization failed: \(cause)")
        }
    }
#endif
