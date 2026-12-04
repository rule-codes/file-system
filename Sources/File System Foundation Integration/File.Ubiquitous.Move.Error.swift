#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
    import Foundation
    import Path_Foundation_Integration

    extension File.Ubiquitous.Move {

        /// Why a coordinated move did not happen.
        public enum Error: Swift.Error, Sendable {

            /// The file coordinator refused the move, or gave a location that is not a path.
            case coordination

            /// The move itself failed.
            case move(File.System.Move.Error)
        }
    }
#endif
