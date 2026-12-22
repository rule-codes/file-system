extension File.Directory.Contents {

    public enum Control {

        case `continue`

        case `break`
    }
}

extension File.Directory.Contents.Control: Swift.Sendable {}
