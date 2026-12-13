#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Bookmark {

        public enum Error: Swift.Error, Equatable, Sendable {

            case forbidden

            case unresolved

            case path(File.Path.Error)
        }
    }

#endif
