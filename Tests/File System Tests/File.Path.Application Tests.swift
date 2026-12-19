import Testing

@testable import File_System

@Suite struct `File.Path.Application Tests` {
    @Test func `an application's support folder is the platform's own`() throws {
        let support = try File.Path.Application.support.description
        #if canImport(Darwin)
            #expect(support.hasSuffix("/Library/Application Support"))
        #elseif !os(Windows)
            #expect(support.hasPrefix("/"))
        #endif
    }
}
