#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    extension File.Ubiquitous {

        public enum Error: Swift.Error, Equatable, Sendable {

            case unavailable

            case timeout

            case cancelled
        }
    }

#endif
