#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
    import Foundation
    import Path_Foundation_Integration

    extension File.Ubiquitous.Move {

        public enum Error: Swift.Error, Sendable {

            case coordination

            case move(File.System.Move.Error)
        }
    }
#endif
