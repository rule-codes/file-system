public import Kernel

extension File.System.Write.Streaming {

    public struct Context: ~Copyable, Sendable {

        public var descriptor: Kernel.Descriptor

        /// Where the write goes: the final path, its parent, and the temporary file of an atomic write.
        public let destination: Destination

        public let durability: File.System.Write.Durability

        public let isAtomic: Bool

        public let strategy: Atomic.Strategy?

        public init(
            descriptor: consuming Kernel.Descriptor,
            destination: Destination,
            durability: File.System.Write.Durability,
            isAtomic: Bool,
            strategy: Atomic.Strategy?
        ) {
            self.descriptor = consume descriptor
            self.destination = destination
            self.durability = durability
            self.isAtomic = isAtomic
            self.strategy = strategy
        }
    }
}

extension File.System.Write.Streaming.Context {

    /// The paths of a streaming write.
    public struct Destination: Sendable {

        /// The temporary file an atomic write writes before it renames it, or `nil` for a direct write.
        public let temporary: File.Path?

        /// The path the write ends at, with its links resolved.
        public let resolved: File.Path

        /// The directory that holds ``resolved``.
        public let parent: File.Path

        public init(temporary: File.Path?, resolved: File.Path, parent: File.Path) {
            self.temporary = temporary
            self.resolved = resolved
            self.parent = parent
        }
    }
}

extension File.System.Write.Streaming.Context {

    @available(
        *,
        deprecated,
        message: "rewrite: .init(descriptor: $0, destination: .init(temporary: $1, resolved: $2, parent: $3), durability: $4, isAtomic: $5, strategy: $6)"
    )
    public init(
        descriptor: consuming Kernel.Descriptor,
        tempPath: File.Path?,
        resolvedPath: File.Path,
        parentPath: File.Path,
        durability: File.System.Write.Durability,
        isAtomic: Bool,
        strategy: File.System.Write.Streaming.Atomic.Strategy?
    ) {
        self.init(
            descriptor: descriptor,
            destination: Destination(temporary: tempPath, resolved: resolvedPath, parent: parentPath),
            durability: durability,
            isAtomic: isAtomic,
            strategy: strategy
        )
    }

    @available(*, deprecated, renamed: "destination.temporary")
    public var tempPath: File.Path? { destination.temporary }

    @available(*, deprecated, renamed: "destination.resolved")
    public var resolvedPath: File.Path { destination.resolved }

    @available(*, deprecated, renamed: "destination.parent")
    public var parentPath: File.Path { destination.parent }
}

extension File.System.Write.Streaming.Context {

    borrowing func write(
        chunk span: borrowing Swift.Span<Byte>
    ) throws(File.System.Write.Error) {
        try File.System.Write.writeAll(span, to: descriptor)
    }

    borrowing func write(
        chunk buffer: UnsafeRawBufferPointer
    ) throws(File.System.Write.Error) {
        try unsafe File.System.Write.writeAllRaw(buffer, to: descriptor)
    }

    borrowing func sync() throws(File.System.Write.Error) {
        try File.System.Write.syncFile(descriptor, durability: durability)
    }
}
