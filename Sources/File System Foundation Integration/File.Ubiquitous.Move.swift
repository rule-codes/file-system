#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)

    import Foundation
    import Path_Foundation_Integration

    extension File.Ubiquitous {

        public enum Move {}
    }

    extension File.Ubiquitous {

        @discardableResult
        public static func move(
            from source: File.Path,
            to destination: File.Path
        ) throws(File.Ubiquitous.Move.Error) -> File.Path {
            let coordinator = NSFileCoordinator()
            var coordination: NSError?
            var moved: Result<File.Path, File.Ubiquitous.Move.Error> = .failure(.coordination)
            unsafe coordinator.coordinate(
                writingItemAt: URL(source),
                options: .forMoving,
                writingItemAt: URL(destination),
                options: [],
                error: &coordination
            ) { from, to in
                do throws(File.Path.Error) {
                    let from = try File.Path(from)
                    let to = try File.Path(to)
                    do throws(File.System.Move.Error) {
                        let placed = try File.System.Move.free(from: from, to: to)
                        coordinator.item(at: URL(from), didMoveTo: URL(placed))
                        moved = .success(placed)
                    } catch {
                        moved = .failure(.move(error))
                    }
                } catch {
                    moved = .failure(.coordination)
                }
            }
            guard coordination == nil else { throw .coordination }
            return try moved.get()
        }
    }

#endif
