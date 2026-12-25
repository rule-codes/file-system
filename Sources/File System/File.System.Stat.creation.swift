public import Kernel

#if canImport(Darwin)
    internal import Apple_Darwin
#elseif os(Linux)
    internal import Linux_Kernel
    internal import Time
#endif

extension File.System.Stat {

    public static func creation(
        at path: borrowing File.Path,
        links: File.System.Link.Resolution = .followed
    ) throws(Kernel.File.Stats.Error) -> Time.Instant? {
        #if canImport(Darwin)
            let stats =
                links == .followed
                ? try Apple.Darwin.File.Stats.get(path: path)
                : try Apple.Darwin.File.Stats.lget(path: path)
            return stats.birthtime
        #else
            _ = try Self.info(at: path, links: links)

            #if os(Linux)
                do {
                    let found = try Kernel.File.Statx.get(
                        path: path.view,
                        mask: .birthTime,
                        options: links == .followed ? [] : .noFollow
                    )
                    guard found.mask.contains(.birthTime) else { return nil }
                    return Time.Instant(
                        _unchecked: (),
                        secondsSinceUnixEpoch: found.birthTime.seconds,
                        nanosecondFraction: Int32(found.birthTime.nanoseconds)
                    )
                } catch {
                    return nil
                }
            #else
                return nil
            #endif
        #endif
    }
}
