extension File.System.Create {

    public struct Options: Sendable {

        public var permissions: File.System.Metadata.Permissions?

        public init(permissions: File.System.Metadata.Permissions? = nil) {
            self.permissions = permissions
        }
    }
}

extension File.System.Create.Options: Swift.Equatable {}
extension File.System.Create.Options: Swift.Hashable {}
