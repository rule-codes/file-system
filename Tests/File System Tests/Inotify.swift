#if Watch
    #if os(Linux)

        import Glibc

        import File_System
        import Kernel
        import Kernel_File

        enum Inotify {}

        extension Inotify {

            static func watches(on nodes: [Kernel.Inode]) throws(File.Directory.Contents.Error) -> Int {
                let wanted = Set(nodes.map { "ino:" + Swift.String($0.rawValue, radix: 16) })
                let table: File.Path = "/proc/self/fdinfo"
                var count = 0
                for entry in try File.Directory.Contents.list(at: File.Directory(table)) {
                    let name = Swift.String(entry.name)
                    guard let name, let stream = unsafe fopen("/proc/self/fdinfo/" + name, "r") else { continue }
                    var line = [CChar](repeating: 0, count: 512)
                    while unsafe fgets(&line, 512, stream) != nil {
                        let text = Swift.String(decoding: line.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                        guard text.hasPrefix("inotify ") else { continue }
                        if text.split(separator: " ").contains(where: { wanted.contains(Swift.String($0)) }) { count += 1 }
                    }
                    unsafe fclose(stream)
                }
                return count
            }
        }

    #endif
#endif
