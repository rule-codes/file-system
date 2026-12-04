#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    public import Foundation

    extension File.Ubiquitous.Upload {

        /// Why a file did not reach iCloud.
        public enum Failure: Hashable, Sendable {

            /// The account's iCloud storage is full.
            case quota

            /// iCloud's servers could not be reached.
            case unavailable

            /// Anything else.
            case other

            /// The failure an upload error names; nil for no error.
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
