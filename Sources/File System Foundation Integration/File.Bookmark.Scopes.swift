#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration

    extension File.Bookmark {

        @MainActor
        public final class Scopes {

            private var open: [Swift.String: URL] = [:]

            nonisolated public init() {}

            isolated deinit {
                for url in open.values { url.stopAccessingSecurityScopedResource() }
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
            open.removeValue(forKey: key)?.stopAccessingSecurityScopedResource()
        }

        private func hold(_ url: URL, as key: Swift.String) {
            guard url.startAccessingSecurityScopedResource() else { return }
            open.updateValue(url, forKey: key)?.stopAccessingSecurityScopedResource()
        }
    }

#endif
