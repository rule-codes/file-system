extension File.System.Delete {

    public enum Contents: Sendable, Equatable, Hashable {

        case kept

        case deleted
    }
}
