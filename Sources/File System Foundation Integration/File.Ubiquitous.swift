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
            // swift-linter:disable:next do throws for typed catch
            // REASON: FileManager.startDownloadingUbiquitousItem throws untyped; any failure to start is unavailable.
            do {
                try FileManager.default.startDownloadingUbiquitousItem(at: url)
            } catch {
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
            // swift-linter:disable:next try optional
            // REASON: URL.resourceValues throws untyped; a file whose values cannot be read is treated as local, so reading it reports what is wrong.
            guard let values = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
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
            // swift-linter:disable:next try optional
            // REASON: URL.resourceValues throws untyped; a file whose values cannot be read has no conflict to settle.
            (try? URL(path).resourceValues(forKeys: [.ubiquitousItemHasUnresolvedConflictsKey]))?
                .ubiquitousItemHasUnresolvedConflicts == true
        }

        @discardableResult
        public static func settle(_ path: File.Path) -> [File.Path] {
            let url = URL(path)
            let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? []
            // swift-linter:disable:next try optional
            // REASON: Data(contentsOf:) throws untyped; a file that cannot be read keeps every differing version.
            let current = try? Data(contentsOf: url)
            var copies: [File.Path] = []
            var kept = 0
            for version in versions {
                // swift-linter:disable:next try optional
                // REASON: Data(contentsOf:) throws untyped; a version that cannot be read stays unresolved.
                guard let bytes = try? Data(contentsOf: version.url) else { continue }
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
                // swift-linter:disable:next try optional
                // REASON: NSFileVersion.removeOtherVersionsOfItem throws untyped; versions left are dropped on a later settle.
                try? NSFileVersion.removeOtherVersionsOfItem(at: url)
            }
            return copies
        }
    }

#endif
