extension File.System.Trash {

    public enum Error: Swift.Error, Sendable, Equatable {

        case missing

        case denied

        case unavailable
    }
}
