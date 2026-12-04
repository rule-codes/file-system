public import File_System
import Kernel

extension Test.Glob {

    /// The tree of files the glob tests match against.
    public enum Fixture {}
}

extension Test.Glob.Fixture {

    /// The files of the fixture, relative to its directory.
    public static let files = [
        "file1.txt",
        "file2.txt",
        "file3.md",
        ".hidden.txt",
        "src/main.swift",
        "src/test.swift",
        "src/util.swift",
        "docs/readme.md",
        "docs/guide.md",
        ".config/settings.json",
    ]

    /// Makes the fixture's files, empty, in `directory`.
    public static func create(in directory: File.Directory) throws(Error) {
        for file in files {
            let relative: File.Path
            do throws(File.Path.Error) {
                relative = try File.Path(file)
            } catch {
                throw .path(error)
            }
            let fullPath = directory.path.appending(relative)

            if let parent = fullPath.parent, !File.System.Stat.exists(at: parent) {
                do throws(File.System.Create.Directory.Error) {
                    try File.System.Create.Directory.create(at: parent)
                } catch {
                    throw .directory(error)
                }
            }

            do throws(File.System.Write.Atomic.Error) {
                try File.System.Write.Atomic.write([Byte]().span, to: fullPath)
            } catch {
                throw .write(error)
            }
        }
    }
}

@available(*, deprecated, renamed: "Test.Glob.Fixture.create(in:)")
public func createGlobTestFiles(in directory: File.Directory) throws {
    try Test.Glob.Fixture.create(in: directory)
}
