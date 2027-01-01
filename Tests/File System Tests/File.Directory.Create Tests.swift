import File_System
import File_System_Test_Support
import Kernel
import Standard_Library_Extensions_Test_Support
import Testing

#if Threads
    import Either
    import Thread
#endif

extension File.Directory.Create {
    @Suite
    struct Test {}
}

extension File.Directory.Create.Test {
    private static func make(_ path: File.Path) async throws(File.System.Create.Directory.Error) {
        try File.Directory(path).create.recursive()
    }

    private static func remove(_ path: File.Path) async throws(File.System.Delete.Error) {
        try File.Directory(path).delete.recursive()
        try File(path / "gone").delete.existing()
    }

    @Test(.hang)
    func `in an async context the synchronous create and delete keep their meaning`() async throws {
        try await File.Directory.temporary { dir in
            let path = dir.path / "a" / "b"
            try await Self.make(path)
            #expect(File.System.Stat.isDirectory(at: path))

            try await Self.remove(dir.path / "a")
            #expect(!File.System.Stat.exists(at: dir.path / "a"))
        }
    }
}

#if Threads
    extension File.Directory.Create.Test {
        @Test(.hang)
        func `the thread pool forms create and delete on the pool they are given`() async throws {
            try await File.Directory.temporary { dir in
                let path = dir.path / "a" / "b"
                try await File.Directory(path).create.recursive(on: .shared)
                #expect(File.System.Stat.isDirectory(at: path))

                try await File.Directory(dir.path / "a").delete.recursive(on: .shared)
                #expect(!File.System.Stat.exists(at: dir.path / "a"))
                try await File(dir.path / "gone").delete.existing(on: .shared)
            }
        }
    }
#endif
