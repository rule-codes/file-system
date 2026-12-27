import File_System
import Testing

extension `Path.Component Tests` {
    @Suite
    struct Bound {
        @Suite
        struct Unit {}

        @Suite
        struct `Edge Case` {}
    }
}

extension `Path.Component Tests`.Bound.Unit {

    @Test
    func `a component within the bound comes back unchanged`() throws {
        let component: Path.Component = try Path.Component("report.pdf")
        #expect(component.bounded(to: 10) == component)
        #expect(component.bounded() == component)
    }

    #if !os(Windows)
        @Test
        func `a component of exactly the bound keeps units that are no text`() {
            let units: [UInt8] = [0x61, 0xFF]
            let component = Path.Component(unchecked: units.span)
            #expect(component.string.utf8.count == 4)
            #expect(component.bounded(to: 4) == component)
        }

        @Test
        func `a component that holds a line break is cut and keeps it`() {
            let component = Path.Component(unchecked: "a\nbcdef".utf8.span)
            #expect(component.bounded(to: 3)?.string == "a\nb")
        }
    #endif

    @Test
    func `a long component is cut to the byte count`() throws {
        let component: Path.Component = try Path.Component("abcdefghij")
        #expect(component.bounded(to: 4)?.string == "abcd")
    }

    @Test
    func `the cut never splits a character`() throws {
        let composed: Path.Component = try Path.Component("ab\u{E9}")
        #expect(composed.bounded(to: 3)?.string == "ab")
        let decomposed: Path.Component = try Path.Component("ab\u{65}\u{301}")
        #expect(decomposed.bounded(to: 4)?.string == "ab")
        #expect(decomposed.bounded(to: 5)?.string == "ab\u{65}\u{301}")
    }

    @Test
    func `the default bound is the portable 255 bytes`() throws {
        let long = try Path.Component(cleaning: Swift.String(repeating: "\u{E9}", count: 200), fallback: Path.Component("x"))
        let bounded = long.bounded()
        #expect(Path.Component.limit == 255)
        #expect(bounded?.string.utf8.count == 254)
        #expect(bounded?.string.utf16.count == 127)
    }
}

extension `Path.Component Tests`.Bound.`Edge Case` {

    @Test
    func `nothing fits when the first character is larger than the bound`() throws {
        let component: Path.Component = try Path.Component("\u{1F600}x")
        #expect(component.bounded(to: 3) == nil)
        #expect(component.bounded(to: .zero) == nil)
        #expect(component.bounded(to: 4)?.string == "\u{1F600}")
    }

    @Test
    func `the cut keeps a trailing space for the caller to resolve`() throws {
        let component: Path.Component = try Path.Component("ab cd")
        #expect(component.bounded(to: 3)?.string == "ab ")
    }
}

extension `Path.Component Tests`.Bound.Unit {

    @Test(arguments: ["report.pdf", "ab\u{E9}\u{65}\u{301}z", "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}a", "\u{1F1F3}\u{1F1F1}\u{1F1E7}\u{1F1EA}"])
    func `at every length the cut keeps the characters that fit, counted one by one`(text: Swift.String) throws {
        let component: Path.Component = try Path.Component(text)
        for bound in 0...text.utf8.count + 1 {
            var kept = ""
            for character in text {
                guard kept.utf8.count + character.utf8.count <= bound else { break }
                kept.append(character)
            }
            #expect(component.bounded(to: Cardinal(UInt(bound)))?.string == (kept.isEmpty ? nil : kept))
        }
    }
}
