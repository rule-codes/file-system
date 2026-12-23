#if canImport(Darwin)

    import Kernel
    import Kernel_File

    extension File.System.Metadata.Immutability {

        public static func isSet(
            at path: borrowing File.Path,
            links: File.System.Link.Resolution = .followed
        ) throws(Error) -> Bool {
            let options = try Kernel.File.Flags.get(
                path: path.view,
                resolution: links == .followed ? .follow : .link
            )
            return !options.isDisjoint(with: [.userImmutable, .systemImmutable])
        }
    }

#elseif os(Linux)

    import Kernel
    import Kernel_File

    extension File.System.Metadata.Immutability {

        public static func isSet(
            at path: borrowing File.Path,
            links: File.System.Link.Resolution = .followed
        ) throws(Error) -> Bool {
            let metadata = try Kernel.File.Statx.get(
                path: path.view,
                options: links == .followed ? [] : .noFollow
            )
            return metadata.attributes.contains(.immutable)
        }
    }

#endif
