#if Interface
    public import File_System
    public import File_System_Interface

    #if !os(Windows)
        import Kernel_File
    #endif

    extension File.System.Writing {
        public enum Laws {}
    }

    extension File.System.Writing.Laws {
        public static func writes(
            _ writing: File.System.Writing,
            observed reading: File.System.Reading,
            _ bytes: [Byte],
            to path: File.Path
        ) -> Bool {
            do throws(File.System.Write.Atomic.Error) {
                try writing.write(bytes, to: path, intermediates: .required, options: .init())
            } catch {
                return false
            }
            return File.System.Reading.Laws.bytes(reading, at: path) == bytes
        }

        public static func copies(
            _ writing: File.System.Writing,
            observed reading: File.System.Reading,
            from source: File.Path,
            to destination: File.Path
        ) -> Bool {
            guard let held = File.System.Reading.Laws.bytes(reading, at: source) else { return false }
            do throws(File.System.Copy.Error) {
                try writing.copy(from: source, to: destination, options: .init())
            } catch {
                return false
            }
            return File.System.Reading.Laws.bytes(reading, at: source) == held
                && File.System.Reading.Laws.bytes(reading, at: destination) == held
        }

        public static func moves(
            _ writing: File.System.Writing,
            observed reading: File.System.Reading,
            from source: File.Path,
            to destination: File.Path
        ) -> Bool {
            guard let held = File.System.Reading.Laws.bytes(reading, at: source) else { return false }
            do throws(File.System.Move.Error) {
                try writing.move(from: source, to: destination, options: .init())
            } catch {
                return false
            }
            return !reading.exists(at: source) && File.System.Reading.Laws.bytes(reading, at: destination) == held
        }

        public static func deletes(
            _ writing: File.System.Writing,
            observed reading: File.System.Reading,
            at path: File.Path
        ) -> Bool {
            guard reading.exists(at: path) else { return false }
            do throws(File.System.Delete.Error) {
                try writing.delete(at: path, contents: .kept)
            } catch {
                return false
            }
            return !reading.exists(at: path)
        }
    }
#endif
