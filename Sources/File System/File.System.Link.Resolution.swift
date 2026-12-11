extension File.System.Link {

    public enum Resolution: Sendable, Equatable, Hashable {

        case followed

        case unfollowed
    }
}
