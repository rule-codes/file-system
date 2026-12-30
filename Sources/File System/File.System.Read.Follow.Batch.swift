extension File.System.Read.Follow {

    public struct Batch: Sendable, Equatable {

        public let lines: [[Byte]]

        public let continuity: Continuity

        public init(lines: [[Byte]], continuity: Continuity) {
            self.lines = lines
            self.continuity = continuity
        }
    }
}

extension File.System.Read.Follow.Batch: Swift.Hashable {}
