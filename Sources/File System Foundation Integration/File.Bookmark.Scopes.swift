#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration
    import Synchronization

    extension File.Bookmark {

        public final class Scopes: Sendable {

            private let open = Mutex<[Swift.String: URL]>([:])

            public init() {}

            deinit {
                for url in open.withLock({ $0.values }) { url.stopAccessingSecurityScopedResource() }
            }
        }
    }

    extension File.Bookmark.Scopes {

        public func open(_ resolution: File.Bookmark.Resolution, as key: Swift.String) {
            hold(resolution.url, as: key)
        }

        public func open(_ path: File.Path, as key: Swift.String) {
            hold(URL(path), as: key)
        }

        public func close(_ key: Swift.String) {
            open.withLock { $0.removeValue(forKey: key) }?.stopAccessingSecurityScopedResource()
        }

        private func hold(_ url: URL, as key: Swift.String) {
            guard url.startAccessingSecurityScopedResource() else { return }
            let previous = open.withLock { $0.updateValue(url, forKey: key) }
            previous?.stopAccessingSecurityScopedResource()
        }
    }

#endif
