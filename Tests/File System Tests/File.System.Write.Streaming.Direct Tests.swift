import Kernel
import Testing

@testable import File_System

enum `File.System.Write.Streaming.Direct Tests` {}

extension `File.System.Write.Streaming.Direct Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `File.System.Write.Streaming.Direct Tests`.Test.Unit {

    @Test
    func `Direct namespace exists`() {
        _ = File.System.Write.Streaming.Direct.self
        _ = File.System.Write.Streaming.Direct.Options.self
        _ = File.System.Write.Streaming.Direct.Strategy.self
    }
}
