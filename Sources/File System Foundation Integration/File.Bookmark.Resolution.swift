#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation

    extension File.Bookmark {

        public struct Resolution: Sendable {

            public let path: File.Path

            public let stale: Bool

            let url: URL
        }
    }

#endif
