extension File.System.Trash {

    public enum Error: Swift.Error, Equatable {

        case missing

        case forbidden

        case unavailable
    }
}
