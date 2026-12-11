#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    public import Foundation

    extension File.Ubiquitous.Upload {

        public enum Failure: Hashable, Sendable {

            case quota

            case unavailable

            case other

            public init?(_ error: NSError?) {
                guard let error else { return nil }
                guard error.domain == NSCocoaErrorDomain else {
                    self = .other
                    return
                }
                self =
                    switch error.code {
                    case NSUbiquitousFileNotUploadedDueToQuotaError: .quota
                    case NSUbiquitousFileUbiquityServerNotAvailable: .unavailable
                    default: .other
                    }
            }
        }
    }

#endif
