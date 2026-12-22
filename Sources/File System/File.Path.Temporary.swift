internal import Environment
internal import Path

extension File.Path {

    public enum Temporary: Swift.Sendable {}
}

extension File.Path.Temporary {

    public static func sibling(
        of path: File.Path,
        prefix: Swift.String,
        suffix: Swift.String = ""
    ) throws(Error) -> File.Path {
        guard let parent = path.parent else {
            throw .parent
        }

        let component = try randomComponent(prefix, suffix)
        return parent / component
    }

    public static var directory: File.Path {
        get throws(File.Path.Error) {
            try File.Path(directoryText)
        }
    }

    private static var directoryText: Swift.String {
        #if os(Windows)
            Environment.read("TEMP") ?? Environment.read("TMP") ?? "C:\\Temp"
        #else
            var text: Swift.String = "/tmp"
            if let value = Environment.read("TMPDIR") {
                text = value
            }
            return text
        #endif
    }

    public static func unique(
        prefix: Swift.String,
        suffix: Swift.String = ""
    ) throws(Error) -> File.Path {
        let temporaryDirectory: File.Path.Small<256>
        do throws(File.Path.Error) {
            temporaryDirectory = try File.Path.Small<256>(directoryText)
        } catch {
            throw .directory(error)
        }
        let component = try randomComponent(prefix, suffix)
        return File.Path(copying: temporaryDirectory.appending(component).view)
    }

    public static func deterministic(
        prefix: Swift.String,
        key: Swift.String,
        suffix: Swift.String
    ) throws(File.Path.Error) -> File.Path {
        let sanitizedKey = Path.sanitized(from: key)
        let trailing = try File.Path.Small<256>(prefix + sanitizedKey + suffix)
        let temporaryDirectory = try File.Path.Small<256>(directoryText)
        return File.Path(copying: temporaryDirectory.appending(trailing).view)
    }

    private static func randomComponent(
        _ prefix: Swift.String,
        _ suffix: Swift.String
    ) throws(Error) -> File.Path.Component {
        do throws(File.Path.Component.Error) {
            #if os(Windows)
                _ = try File.Path.Component(prefix + "x" + suffix)
            #else
                if !prefix.isEmpty { _ = try File.Path.Component(prefix) }
                if !suffix.isEmpty { _ = try File.Path.Component(suffix) }
            #endif
        } catch {
            throw .component(error)
        }
        do throws(File.System.Write.Error) {
            return try File.System.Write.component(prefix, random: 16, suffix)
        } catch {
            throw .random
        }
    }
}
