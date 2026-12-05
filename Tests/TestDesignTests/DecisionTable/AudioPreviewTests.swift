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
    func previewsPlayTheFirstThirtySecondsOrTheWholeTrackIfShorter() {
        let columns = RuleColumns(RuleColumn("Track length in seconds", values: [29, 30, 31]))
        let table = RuleTable(columns: columns, rows: [.init(29, action: 29), .init(30, action: 30), .init(31, action: 30)]) { trackSeconds in
            min(trackSeconds, 30)
        }
        #verifyRules(table)
    }
}
