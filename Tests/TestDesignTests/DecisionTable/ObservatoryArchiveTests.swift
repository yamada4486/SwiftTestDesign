import TestDesign
import Testing

struct ObservatoryArchiveTests {
    @Test
    func framePurposeAndExposureDetermineHowLongAnImageIsKept() throws {
        try verifyRules(
            Column("Frame purpose", values: FramePurpose.allCases),
            Column("Exposure of at least 45 seconds", yes: 45, no: 44)
        ) {
            Rule(.value(.guiding), .any, action: .discard)
            Rule(.science, false, action: .keepUntilDawn)
            Otherwise(.archive)
        } perform: { purpose, exposureSeconds in
            purpose.retention(forExposureInSeconds: exposureSeconds)
        } expect: { actual, expected in
            #expect(actual == expected)
        }
    }
}

private enum FramePurpose: CaseIterable {
    case calibration, guiding, science

    func retention(forExposureInSeconds seconds: Int) -> Retention {
        switch self {
        case .calibration: .archive
        case .guiding: .discard
        case .science: seconds >= 45 ? .archive : .keepUntilDawn
        }
    }
}

private enum Retention {
    case archive, discard, keepUntilDawn
}
