import TestDesign
import Testing

struct AudioPreviewTests {
    @Test
    func previewsEndAtTheTrackLengthOrThePlacementLimit() throws {
        try verifyRules(
            Column("Placement", values: PreviewPlacement.allCases),
            Column("Track length in seconds", values: [11, 12, 13, 26, 27, 28])
        ) {
            for seconds in [11, 12] {
                Rule(.any, .value(seconds), action: seconds)
            }
            Rule(.catalog, 13, action: 13)
            Rule(.catalog, 26, action: 26)
            for seconds in [27, 28] {
                Rule(.catalog, seconds, action: 27)
            }
            Otherwise(12)
        } perform: { placement, trackSeconds in
            placement.previewLengthInSeconds(forTrackLasting: trackSeconds)
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}

private enum PreviewPlacement: CaseIterable {
    case catalog, shareCard

    func previewLengthInSeconds(forTrackLasting seconds: Int) -> Int {
        switch self {
        case .catalog: min(seconds, 27)
        case .shareCard: min(seconds, 12)
        }
    }
}
