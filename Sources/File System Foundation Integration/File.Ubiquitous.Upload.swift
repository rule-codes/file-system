#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Ubiquitous {

        /// One file in iCloud: whether it has reached iCloud, and why not when its upload failed.
        public struct Upload: Hashable, Sendable {

            /// Whether the file has reached iCloud.
            public var isUploaded: Bool

            /// Why the upload failed, or nil while it has not.
            public var failure: File.Ubiquitous.Upload.Failure?

            public init(isUploaded: Bool, failure: File.Ubiquitous.Upload.Failure? = nil) {
                self.isUploaded = isUploaded
                self.failure = failure
            }
        }
    }

#endif
