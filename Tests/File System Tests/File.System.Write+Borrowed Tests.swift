import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import String
import Testing

@testable import File_System

@Suite struct `File.System.Write+Borrowed Tests` {
    @Test(
        .hang,
        arguments: [("", .empty), ("/tmp/a\nb", .containsControlCharacters)] as [(Swift.String, File.Path.Error)]
    )
    func `a borrowed text that is no path is refused by both ways to write`(text: Swift.String, reason: File.Path.Error) throws {
        let units = text.utf8.map { File.Path.Char($0) }
        let borrowed = try String::String(units.span)
        #expect(throws: File.System.Write.Atomic.Error.invalidPath(reason)) {
            try File.System.Write.Atomic.write([Byte]().span, to: borrowed.view)
        }
        #expect(throws: File.System.Write.Streaming.Error.invalidPath(reason)) {
            try File.System.Write.Streaming.write([Byte]().span, to: borrowed.view)
        }
    }

    #if os(Linux)
        @Test(.hang)
        func `a name that is no text is written under its own bytes`() throws {
            try File.Directory.temporary { dir in
                let units = [UInt8](dir.path.string.utf8) + [0x2F, 0x61, 0xFF]
                let path = File.Path(units.span)
                let atomic = [Byte](utf8: "atomic")
                try File.System.Write.Atomic.write(atomic.span, to: path.view)
                #expect(try File(path).read.bytes() == atomic)
                let streaming = [Byte](utf8: "streaming")
                try File.System.Write.Streaming.write(streaming.span, to: path.view)
                #expect(try File(path).read.bytes() == streaming)
                #expect(try File.Directory.Contents.names(at: dir).count == 1)
            }
        }
    #endif
}
