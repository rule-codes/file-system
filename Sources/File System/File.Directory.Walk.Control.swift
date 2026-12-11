extension File.Directory.Walk {

    public enum Control: Sendable {

        case `continue`

        case skip

        case `break`
    }
}
