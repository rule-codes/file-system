import File_System
import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Testing

enum `File.Stat Tests` {}

extension `File.Stat Tests` {
    @Suite
    struct Test {}
}

extension `File.Stat Tests`.Test {
    @Test(.hang)
    func `ifExists is nil for a missing file and the info otherwise`() throws {
        try File.Directory.temporary { dir in
            let path = dir.path / "stat.bin"
            #expect(try File(path).stat.existing() == nil)

            let content: [Byte] = ([1, 2, 3] as [UInt8]).map(Byte.init(bitPattern:))
            try File.System.Write.Atomic.write(content.span, to: path)
            #expect(try File(path).stat.existing()?.size.underlying == 3)
        }
    }
}

#if !os(Windows)
    extension `File.Stat Tests`.Test {
        @Test(.hang)
        func `a path that loops is an error, not a missing file`() throws {
            try File.Directory.temporary { dir in
                let link = dir.path / "link"
                try File.System.Link.Symbolic.create(at: link, pointingTo: "link")
                #expect(throws: Kernel.File.Stats.Error.self) { try File(link).stat.existing() }
                #expect(try File(link).stat.existing(links: .unfollowed)?.type == .symbolicLink)
            }
        }
    }
#endif
