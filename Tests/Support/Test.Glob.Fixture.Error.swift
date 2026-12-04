public import File_System

extension Test.Glob.Fixture {

    /// Why the glob fixture could not be made.
    public enum Error: Swift.Error {
        case path(File.Path.Error)
        case directory(File.System.Create.Directory.Error)
        case write(File.System.Write.Atomic.Error)
    }
}
