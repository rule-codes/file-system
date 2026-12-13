#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration
    import Synchronization

    extension File.Bookmark {

        public final class Scopes: Sendable {

            // swift-linter:disable:next lock without reason
            // REASON: open(_:as:) and close are synchronous and called from code that cannot await; the lock keeps the class Sendable without an actor hop.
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
