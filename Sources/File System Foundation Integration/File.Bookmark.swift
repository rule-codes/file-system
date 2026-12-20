#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    public import Foundation
    import Path_Foundation_Integration

    extension File {

        public struct Bookmark: Hashable, Sendable {

            public let bytes: [Byte]

            public init(bytes: [Byte]) {
                self.bytes = bytes
            }
        }
    }

    extension File.Bookmark {

        public init(_ path: File.Path) throws(File.Bookmark.Error) {
            try self.init(URL(path))
        }

        public init(_ url: URL) throws(File.Bookmark.Error) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard
                case .success(let data) = Result(catching: {
                    try url.bookmarkData(options: Self.creation, includingResourceValuesForKeys: nil, relativeTo: nil)
                })
            else { throw .forbidden }
            self.init(bytes: data.map(Byte.init(bitPattern:)))
        }

        public init(_ resolution: File.Bookmark.Resolution) throws(File.Bookmark.Error) {
            try self.init(resolution.url)
        }

        public func resolve() throws(File.Bookmark.Error) -> File.Bookmark.Resolution {
            var stale = false
            guard
                case .success(let url) = Result(catching: {
                    try unsafe URL(
                        resolvingBookmarkData: Data(bytes.map(UInt8.init(bitPattern:))),
                        options: Self.resolution,
                        relativeTo: nil,
                        bookmarkDataIsStale: &stale
                    )
                })
            else { throw .unresolved }
            let path: File.Path
            do throws(File.Path.Error) {
                path = try File.Path(url)
            } catch {
                throw .path(error)
            }
            return File.Bookmark.Resolution(path: path, stale: stale, url: url)
        }
    }

    extension File.Bookmark {

        #if os(macOS) || targetEnvironment(macCatalyst)
            fileprivate static let creation: URL.BookmarkCreationOptions = .withSecurityScope
            fileprivate static let resolution: URL.BookmarkResolutionOptions = .withSecurityScope
        #else
            fileprivate static let creation: URL.BookmarkCreationOptions = []
            fileprivate static let resolution: URL.BookmarkResolutionOptions = []
        #endif
    }

#endif
