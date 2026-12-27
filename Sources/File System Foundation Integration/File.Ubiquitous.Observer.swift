#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation

    extension File.Ubiquitous {

        public static func status(_ identifier: Swift.String? = nil) -> AsyncStream<File.Ubiquitous.Status> {
            AsyncStream { continuation in
                let observation = Task {
                    await Observer(identifier).run { continuation.yield($0) }
                    continuation.finish()
                }
                continuation.onTermination = { _ in observation.cancel() }
            }
        }
    }

    extension File.Ubiquitous {

        actor Observer {
            nonisolated private let queue: DispatchSerialQueue
            private let identifier: Swift.String?

            init(_ identifier: Swift.String?) {
                self.identifier = identifier
                queue = DispatchSerialQueue(label: "File.Ubiquitous.status", qos: .utility)
            }
        }
    }

    extension File.Ubiquitous.Observer {

        nonisolated var unownedExecutor: UnownedSerialExecutor { unsafe queue.asUnownedSerialExecutor() }

        static func operations(on queue: DispatchQueue? = nil) -> OperationQueue {
            let operations = OperationQueue()
            operations.name = "File.Ubiquitous.status"
            operations.maxConcurrentOperationCount = 1
            operations.qualityOfService = .utility
            unsafe operations.underlyingQueue = queue
            return operations
        }

        static func query(on queue: OperationQueue = operations()) -> NSMetadataQuery {
            let query = NSMetadataQuery()
            query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
            query.predicate = NSPredicate(format: "%K LIKE '*'", NSMetadataItemFSNameKey)
            query.operationQueue = queue
            query.notificationBatchingInterval = 1
            return query
        }

        func run(_ yield: (File.Ubiquitous.Status) -> Void) async {
            let (changes, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
            let operations = Self.operations(on: queue)
            let query = Self.query(on: operations)
            let center = NotificationCenter.default
            var observations = [
                center.addObserver(forName: .NSUbiquityIdentityDidChange, object: nil, queue: operations) { _ in signal.yield() }
            ]
            for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
                observations.append(center.addObserver(forName: name, object: query, queue: operations) { _ in signal.yield() })
            }
            query.start()
            signal.yield()
            var last: File.Ubiquitous.Status?
            for await _ in changes {
                let status = status(of: query)
                guard status != last else { continue }
                last = status
                yield(status)
            }
            query.stop()
            observations.forEach(center.removeObserver)
        }

        private func status(of query: NSMetadataQuery) -> File.Ubiquitous.Status {
            let isSignedIn = FileManager.default.ubiquityIdentityToken != nil
            let isAvailable = isSignedIn && FileManager.default.url(forUbiquityContainerIdentifier: identifier) != nil
            var uploads: [File.Ubiquitous.Upload] = []
            query.disableUpdates()
            for case let item as NSMetadataItem in query.results {
                uploads.append(
                    File.Ubiquitous.Upload(
                        isUploaded: (item.value(forAttribute: NSMetadataUbiquitousItemIsUploadedKey) as? Bool) ?? true,
                        failure: File.Ubiquitous.Upload.Failure(item.value(forAttribute: NSMetadataUbiquitousItemUploadingErrorKey) as? NSError)
                    )
                )
            }
            query.enableUpdates()
            return File.Ubiquitous.Status(isSignedIn: isSignedIn, isAvailable: isAvailable, uploads: uploads)
        }
    }

#endif
