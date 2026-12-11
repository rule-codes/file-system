#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Ubiquitous {

        public struct Status: Equatable, Sendable {

            public var isSignedIn: Bool

            public var isAvailable: Bool

            public var uploads: [File.Ubiquitous.Upload]

            public init(isSignedIn: Bool, isAvailable: Bool, uploads: [File.Ubiquitous.Upload]) {
                self.isSignedIn = isSignedIn
                self.isAvailable = isAvailable
                self.uploads = uploads
            }
        }
    }

#endif
