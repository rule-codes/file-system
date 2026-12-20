#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration

    extension File {

        public enum Ubiquitous {}
    }

    extension File.Ubiquitous {

        public static func local(_ path: File.Path) -> Bool {
            local(URL(path))
        }

        public static func download(
            _ path: File.Path,
            limit: Swift.Duration = .seconds(120),
            clock: some _Concurrency.Clock<Swift.Duration> = ContinuousClock()
        ) async throws(File.Ubiquitous.Error) {
            var url = URL(path)
            guard !local(url) else { return }
            guard case .success = Result(catching: { try FileManager.default.startDownloadingUbiquitousItem(at: url) }) else {
                throw .unavailable
            }
            let deadline = clock.now.advanced(by: limit)
            while !local(url) {
                guard clock.now < deadline else { throw .timeout }
                // swift-linter:disable:next do throws for typed catch
                // REASON: Clock.sleep throws untyped CancellationError, its only failure; a cancelled wait is cancelled.
                do {
                    try await clock.sleep(for: .milliseconds(250))
                } catch {
                    throw .cancelled
                }
                url.removeAllCachedResourceValues()
            }
        }

        public static func container(_ identifier: Swift.String? = nil) -> File.Path? {
            guard let url = FileManager.default.url(forUbiquityContainerIdentifier: identifier) else { return nil }
            do throws(File.Path.Error) {
                return try File.Path(url)
            } catch {
                return nil
            }
        }

        private static func local(_ url: URL) -> Bool {
            guard
                case .success(let values) = Result(catching: {
                    try url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
                }),
                values.isUbiquitousItem == true
            else { return true }
            return values.ubiquitousItemDownloadingStatus != .notDownloaded
        }
    }

#endif

#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration

    extension File.Ubiquitous {

        public static func conflicted(_ path: File.Path) -> Bool {
            guard
                case .success(let values) = Result(catching: {
                    try URL(path).resourceValues(forKeys: [.ubiquitousItemHasUnresolvedConflictsKey])
                })
            else { return false }
            return values.ubiquitousItemHasUnresolvedConflicts == true
        }

        @discardableResult
        public static func settle(_ path: File.Path) -> [File.Path] {
            let url = URL(path)
            let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? []
            let current: Data? =
                switch Result(catching: { try Data(contentsOf: url) }) {
                case .success(let data): data
                case .failure: nil
                }
            var copies: [File.Path] = []
            var kept = 0
            for version in versions {
                guard case .success(let bytes) = Result(catching: { try Data(contentsOf: version.url) }) else { continue }
                if bytes != current {
                    let written = Swift.Array(bytes).map(Byte.init(bitPattern:))
                    do throws(File.System.Write.Atomic.Error) {
                        copies.append(try File.System.Write.Atomic.free(written.span, to: path))
                    } catch {
                        continue
                    }
                }
                version.isResolved = true
                kept += 1
            }
            if kept == versions.count {
                _ = Result(catching: { try NSFileVersion.removeOtherVersionsOfItem(at: url) })
            }
            return copies
        }
    }

#endif
