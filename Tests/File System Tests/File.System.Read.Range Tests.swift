import File_System
import File_System_Test_Support
import Kernel
import Testing

@Suite struct `File.System.Read.Range Tests` {

    private static func bytes(_ values: Range<UInt8>) -> [Byte] {
        values.map(Byte.init(bitPattern:))
    }

    @Test(
        arguments: [
            (0, 10, 0..<10),
            (0, 4, 0..<4),
            (3, 4, 3..<7),
            (7, 9, 7..<10),
            (10, 5, 0..<0),
            (99, 5, 0..<0),
            (0, 0, 0..<0),
            (2, Int64.max, 2..<10),
        ] as [(Int64, Int64, Range<UInt8>)]
    )
    func `a range gives the bytes of it that the file holds`(offset: Int64, count: Int64, expected: Range<UInt8>) throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "ten"
            try File(path).write.atomic(Self.bytes(0..<10).span)
            #expect(try File(path).read.bytes(from: .init(offset), count: .init(count)) == Self.bytes(expected))
        }
    }

    @Test(arguments: [(-1, 4), (Int64.min / 2, Int64.max)] as [(Int64, Int64)])
    func `a range before the start fails as a read`(offset: Int64, count: Int64) throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "ten"
            try File(path).write.atomic(Self.bytes(0..<10).span)
            let error = #expect(throws: File.System.Read.Range.Error.self) {
                try File.System.Read.Range.bytes(at: path, from: .init(offset), count: .init(count))
            }
            guard case .read(let cause) = error else {
                Issue.record("\(String(describing: error))")
                return
            }
            #expect(error?.isNotFound == false)
            #expect(error?.description == "Read failed: \(cause)")
        }
    }

    @Test func `a range of a missing file fails as not found, and one below a file does not`() throws {
        try File.Directory.temporary { dir in
            let missing = #expect(throws: File.System.Read.Range.Error.self) {
                try File.System.Read.Range.bytes(at: dir.path / "missing", from: .init(0), count: .init(4))
            }
            #expect(missing?.isNotFound == true)

            #if !os(Windows)
                let path = dir.path / "ten"
                try File(path).write.atomic(Self.bytes(0..<10).span)
                let below = #expect(throws: File.System.Read.Range.Error.self) {
                    try File.System.Read.Range.bytes(at: path / "below", from: .init(0), count: .init(4))
                }
                #expect(below?.isNotFound == false)
            #endif
        }
    }

    #if os(Linux)
        @Test func `a file that states no size is read to the count or to its end`() throws {
            let zeros = try File.System.Read.Range.bytes(at: "/dev/zero", from: .init(0), count: .init(200_000))
            #expect(zeros == [Byte](repeating: Byte(bitPattern: 0), count: 200_000))

            let version = try File.System.Read.Range.bytes(at: "/proc/version", from: .init(0), count: .init(Int64.max))
            #expect(version.starts(with: [Byte](utf8: "Linux version ")))
        }
    #endif
}
