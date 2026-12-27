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
            try File(path).write.append(Self.bytes("x").span)
            #expect(try follow.advance() == .init(lines: [], continuity: .continuous))
            try File(path).write.append(Self.bytes("0\nb\n").span)
            #expect(try follow.advance().lines == [Self.bytes("b")])
        }
    }

    @Test(.timeLimit(.minutes(1)), arguments: [(0, .max), (.max, 0), (.max, .max), (5, 5)] as [(Int64, Int64)])
    func `a file no longer than its head and its tail is given whole, once`(head: Int64, tail: Int64) throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes(tail == 0 ? "\n\n" : "aaaa\nbbbb\n").span)
            var follow = Self.follow(path, head: head, tail: tail)
            let lines = tail == 0 ? [[], []] : [Self.bytes("aaaa"), Self.bytes("bbbb")]
            #expect(try follow.advance() == .init(lines: lines, continuity: .continuous))
            #expect(try follow.advance() == .init(lines: [], continuity: .continuous))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a file given whole says that a line longer than the tail is left out`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("12345\na\n").span)
            var follow = Self.follow(path, head: 4, tail: 4)
            #expect(try follow.advance() == .init(lines: [Self.bytes("a")], continuity: .broken))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a head and a tail below zero hold nothing`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("a\nb\n").span)
            var follow = Self.follow(path, head: -1, tail: -1)
            #expect(try follow.advance() == .init(lines: [], continuity: .broken))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `as much appended as the tail holds is given, and one line of that length`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("a\n").span)
            var follow = Self.follow(path, head: 8, tail: 8)
            _ = try follow.advance()
            try File(path).write.append(Self.bytes("12345678").span)
            #expect(try follow.advance() == .init(lines: [], continuity: .continuous))
            try File(path).write.append(Self.bytes("\nb\n").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("12345678"), Self.bytes("b")], continuity: .continuous))
            try File(path).write.append(Self.bytes("12345").span)
            _ = try follow.advance()
            try File(path).write.append(Self.bytes("6789\nc\n").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("c")], continuity: .broken))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a file cut short or replaced in the middle of a long line starts again`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "log"
            try File(path).write.atomic(Self.bytes("a\n").span)
            var follow = Self.follow(path, head: 8, tail: 8)
            _ = try follow.advance()
            for text in ["12345678", "9"] {
                try File(path).write.append(Self.bytes(text).span)
                _ = try follow.advance()
            }
            try File(path).write.atomic(Self.bytes("123\n456\n").span)
            #expect(try follow.advance() == .init(lines: [Self.bytes("123"), Self.bytes("456")], continuity: .broken))
            try File.System.Write.Streaming.write(Self.bytes("b\n"), to: path, options: .init(commit: .direct(.init())))
            #expect(try follow.advance() == .init(lines: [Self.bytes("b")], continuity: .broken))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a missing file and one that is no file fail in the step that finds out`() throws {
        try File.Directory.temporary { dir in
            var missing = Self.follow(dir.path / "missing")
            let stat = #expect(throws: File.System.Read.Follow.Error.self) { try missing.advance() }
            if case .stat = stat {} else { Issue.record("\(String(describing: stat))") }
            #if !os(Windows)
                var folder = Self.follow(dir.path, head: .max, tail: .max)
                let read = #expect(throws: File.System.Read.Follow.Error.self) { try folder.advance() }
                if case .read = read {} else { Issue.record("\(String(describing: read))") }
            #endif
        }
    }
}
