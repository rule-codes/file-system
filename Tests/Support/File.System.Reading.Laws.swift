#if Interface
    public import File_System
    public import File_System_Interface
    import Kernel
    import Kernel_File

    extension File.System.Reading {
        public enum Laws {}
    }

    extension File.System.Reading.Laws {
        public static func agrees(_ reading: File.System.Reading, at path: File.Path) -> Bool {
            let described: Bool
            do throws(Kernel.File.Stats.Error) {
                _ = try reading.info(at: path, links: .followed)
                described = true
            } catch {
                described = false
            }
            return reading.exists(at: path) == described
        }

        public static func sized(_ reading: File.System.Reading, at path: File.Path) -> Bool {
            guard let bytes = bytes(reading, at: path) else { return false }
            do throws(Kernel.File.Stats.Error) {
                return try reading.info(at: path, links: .followed).size.underlying == Int64(bytes.count)
            } catch {
                return false
            }
        }

        public static func listed(_ reading: File.System.Reading, in directory: File.Directory) -> Bool {
            do throws(File.Directory.Contents.Error) {
                return try reading.list(at: directory).allSatisfy { entry in
                    guard let path = entry.validPath else { return true }
                    do throws(Kernel.File.Stats.Error) {
                        _ = try reading.info(at: path, links: .unfollowed)
                        return true
                    } catch {
                        return false
                    }
                }
            } catch {
                return false
            }
        }

        static func bytes(_ reading: File.System.Reading, at path: File.Path) -> [Byte]? {
            do throws(File.System.Read.Full.Error) {
                return try reading.bytes(at: path)
            } catch {
                return nil
            }
        }
    }
#endif
