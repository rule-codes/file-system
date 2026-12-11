public import File_System

extension Test.Glob.Fixture {

    public enum Error: Swift.Error {
        case path(File.Path.Error)
        case directory(File.System.Create.Directory.Error)
        case write(File.System.Write.Atomic.Error)
    }
}
