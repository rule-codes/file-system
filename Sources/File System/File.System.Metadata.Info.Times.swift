public import Kernel

extension File.System.Metadata.Info {

    public struct Times: Sendable {

        public let access: Time.Instant

        public let modification: Time.Instant

        public let change: Time.Instant

        public init(access: Time.Instant, modification: Time.Instant, change: Time.Instant) {
            self.access = access
            self.modification = modification
            self.change = change
        }
    }
}

extension File.System.Metadata.Info.Times: Swift.Equatable {}
extension File.System.Metadata.Info.Times: Swift.Hashable {}
