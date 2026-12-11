#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Bookmark {

        public enum Error: Swift.Error, Equatable, Sendable {

            case denied

            case unresolved

            case path(File.Path.Error)
        }
    }

#endif
