import File_System_Test_Support
import Kernel
import Testing

@testable import File_System

enum `File.System.Write Tests` {}

extension `File.System.Write Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
        @Suite(.serialized) struct Performance {}
    }
}

extension `File.System.Write Tests`.Test.Unit {

    @Test
    func `Write namespace exists`() {

        _ = File.System.Write.self
        _ = File.System.Write.Append.self
        _ = File.System.Write.Atomic.self
        _ = File.System.Write.Streaming.self
    }
}

#if !os(Windows)
    extension `File.System.Write Tests`.Test.`Edge Case` {
        @Test(.timeLimit(.minutes(1))) func `a move that must not replace names the missing source`() throws {
            try File.Directory.temporary { dir in
                let (source, target) = (dir.path / "missing", dir.path / "target")
                let error = #expect(throws: File.System.Write.Error.self) {
                    try File.System.Write.atomicRenameNoClobber(from: source, to: target)
                }
                guard case .rename(source, target, .ENOENT, _) = error else {
                    Issue.record("\(String(describing: error))")
                    return
                }
            }
        }

        @Test(.timeLimit(.minutes(1))) func `a directory that cannot be opened or flushed is named with its code`() throws {
            try File.Directory.temporary { dir in
                let missing = dir.path / "missing"
                let opened = #expect(throws: File.System.Write.Error.self) { try File.System.Write.syncDirectory(missing) }
                guard case .directory(missing, .ENOENT, _) = opened else {
                    Issue.record("\(String(describing: opened))")
                    return
                }
            }
            #if os(Linux)
                let flushed = #expect(throws: File.System.Write.Error.self) { try File.System.Write.syncDirectory("/dev/null") }
                guard case .directory("/dev/null", .EINVAL, _) = flushed else {
                    Issue.record("\(String(describing: flushed))")
                    return
                }
            #endif
        }

        @Test(.timeLimit(.minutes(1))) func `a temporary name keeps to 255 bytes and never cuts a character`() throws {
            let name = try File.Path.Component("a" + Swift.String(repeating: "é", count: 127))
            let made = try File.System.Write.component(".", name, ".atomic.", "7.", random: 12, ".tmp")
            #expect(made.string.utf8.count == 254)
            #expect(made.string.hasPrefix(".aéé") && made.string.hasSuffix(".tmp"))
            let middle = try #require(made.string.split(separator: ".").dropLast().last)
            #expect(middle.count == 24 && middle.allSatisfy { "0123456789abcdef".contains($0) })
            #expect(!made.string.contains("\u{FFFD}"))
        }
    }
#endif
