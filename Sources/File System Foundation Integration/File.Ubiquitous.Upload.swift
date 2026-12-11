#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Ubiquitous {

        public struct Upload: Hashable, Sendable {

            public var isUploaded: Bool

            public var failure: File.Ubiquitous.Upload.Failure?

            public init(isUploaded: Bool, failure: File.Ubiquitous.Upload.Failure? = nil) {
                self.isUploaded = isUploaded
                self.failure = failure
            }
        }
    }

#endif
