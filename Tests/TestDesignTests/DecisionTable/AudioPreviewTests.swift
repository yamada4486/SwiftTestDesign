//
//  AudioPreviewTests.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/03.
//

import TestDesign
import Testing

struct AudioPreviewTests {
    @Test
    func previewsPlayTheFirstThirtySecondsOrTheWholeTrackIfShorter() async {
        await #verifyRules(PreviewLengthTable())
    }
}

private struct PreviewLengthTable: RuleTable {
    var columns: some RuleColumns {
        RuleColumn("Track length in seconds", values: [29, 30, 31])
    }

    var rows: some RuleRows {
        RuleRow(values: 29, action: 29)
        RuleRow(values: 30, action: 30)
        RuleRow(values: 31, action: 30)
    }

    func perform(_ seconds: Int) -> Int {
        min(seconds, 30)
    }
}
