import File_System
import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Testing

#if Threads
    import Either
    import Thread
#endif

@Suite struct `File.Delete Tests` {
    @Test(.hang)
    func `existing deletes a file, passes over a missing one and keeps a folder that is not empty`() throws {
        try File.Directory.temporary { dir in
            let folder = dir.path / "folder"
            try File.System.Create.Directory.create(at: folder)
            let file = File(folder / "file")
            try File.System.Write.Atomic.write([Byte](utf8: "text"), to: file.path)

            let error = #expect(throws: File.System.Delete.Error.self) { try File(folder).delete.existing() }
            #expect(error?.isDirectoryNotEmpty == true)

            try file.delete.existing()
            #expect(!file.stat.exists)
            try file.delete.existing()
        }
    }

    #if Threads
        @Test(.hang)
        func `existing on a pool deletes a file, passes over a missing one and keeps a folder that is not empty`() async throws {
            try await File.Directory.temporary { dir in
                let folder = dir.path / "folder"
                try File.System.Create.Directory.create(at: folder)
                let file = File(folder / "file")
                try File.System.Write.Atomic.write([Byte](utf8: "text"), to: file.path)

                let error = await #expect(throws: Either<Thread.Pool.Error, File.System.Delete.Error>.self) {
                    try await File(folder).delete.existing(on: .shared)
                }
                if case .right(let cause) = error { #expect(cause.isDirectoryNotEmpty) } else { Issue.record("\(String(describing: error))") }

                try await file.delete.existing(on: .shared)
                #expect(!file.stat.exists)
                try await file.delete.existing(on: .shared)
            }
        }
    #endif
}
