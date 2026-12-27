import File_System
import File_System_Test_Support
import Kernel
import Testing

@Suite struct `File.System.Read.Follow Tests` {

    private static func bytes(_ text: Swift.String) -> [Byte] {
        text.utf8.map(Byte.init(bitPattern:))
    }

    private static func follow(_ path: File.Path, head: Int64 = 64, tail: Int64 = 64) -> File.System.Read.Follow {
        File.System.Read.Follow(path: path, head: .init(head), tail: .init(tail))
    }

    @Test func `appended lines are given once, and a half-written line when it ends`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("one\ntw").span)
            var follow = Self.follow(path)
            #expect(try follow.advance().lines == [Self.bytes("one")])
            try File(path).write.append(Self.bytes("o\n\nthr").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("two"), []], continuity: .continuous))
            #expect(try follow.advance().lines == [])
            try File(path).write.append(Self.bytes("ee\n").span)
            #expect(try follow.advance().lines == [Self.bytes("three")])
        }
    }

    @Test func `a long file gives the whole lines of its head and its tail`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("aaaa\nbbbb\ncccc\ndddd\neeee\n").span)
            var follow = Self.follow(path, head: 7, tail: 10)
            let batch = try follow.advance()
            #expect(batch.lines == [Self.bytes("aaaa"), Self.bytes("dddd"), Self.bytes("eeee")])
            #expect(batch.continuity == .broken)
        }
    }

    @Test func `more appended than the tail holds gives the tail alone`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("aaaa\n").span)
            var follow = Self.follow(path, head: 8, tail: 8)
            _ = try follow.advance()
            try File(path).write.append(Self.bytes("bbbb\ncccc\ndddd\n").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("dddd")], continuity: .broken))
        }
    }

    @Test func `a file replaced by another is read from its start`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("aaaa\nhalf").span)
            var follow = Self.follow(path)
            _ = try follow.advance()
            try File(path).write.atomic(Self.bytes("new\n").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("new")], continuity: .broken))
        }
    }

    @Test func `a line longer than the tail is left out whole`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("a\n").span)
            var follow = Self.follow(path, head: 8, tail: 8)
            _ = try follow.advance()
            try File(path).write.append(Self.bytes("123456").span)
            _ = try follow.advance()
            try File(path).write.append(Self.bytes("789").span)
            #expect(try follow.advance() == .init(lines: [], continuity: .broken))
            try File(path).write.append(Self.bytes("0\nb\n").span)
            #expect(try follow.advance().lines == [Self.bytes("b")])
        }
    }

    @Test func `a missing file is an error`() throws {
        try File.Directory.temporary { dir in
            var follow = Self.follow(dir.path / "missing")
            #expect(throws: File.System.Read.Follow.Error.self) { try follow.advance() }
        }
    }
}
