#if canImport(Darwin)

    import Kernel
    import Kernel_File

    extension File.System.Metadata.Immutability {

        public static func set(
            at path: borrowing File.Path,
            links: File.System.Link.Resolution = .followed
        ) throws(Error) {
            var options = try Kernel.File.Flags.get(path: path.view, resolution: links == .followed ? .follow : .link)
            options.insert(.userImmutable)
            try Kernel.File.Flags.set(options, path: path.view, resolution: links == .followed ? .follow : .link)
        }

        public static func remove(
            at path: borrowing File.Path,
            links: File.System.Link.Resolution = .followed
        ) throws(Error) {
            var options = try Kernel.File.Flags.get(path: path.view, resolution: links == .followed ? .follow : .link)
            options.remove(.userImmutable)
            try Kernel.File.Flags.set(options, path: path.view, resolution: links == .followed ? .follow : .link)
        }
    }

#endif
