import TestDesign
import Testing

struct AudioPreviewTests {
    @Test
    func previewsPlayTheFirstThirtySecondsOrTheWholeTrackIfShorter() throws {
        try verifyRules(Column("Track length in seconds", values: [29, 30, 31])) {
            Rule(29, action: 29)
            Rule(30, action: 30)
            Rule(31, action: 30)
        } perform: { trackSeconds in
            min(trackSeconds, 30)
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}
