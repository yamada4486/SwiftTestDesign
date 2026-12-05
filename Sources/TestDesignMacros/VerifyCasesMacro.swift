//
//  VerifyCasesMacro.swift
//  SwiftTestDesign
//
//  Created by yamada4486 on 2026/12/05.
//

import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

@main
struct TestDesignPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        VerifyRulesMacro.self,
        VerifyTransitionsMacro.self
    ]
}

protocol VerifyCasesMacro: ExpressionMacro {
    static var tableType: TypeSyntax { get }
}

enum VerifyRulesMacro: VerifyCasesMacro {
    static let tableType: TypeSyntax = "TestDesign::RuleTable"
}

enum VerifyTransitionsMacro: VerifyCasesMacro {
    static let tableType: TypeSyntax = "TestDesign::TransitionTable"
}

extension VerifyCasesMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        guard let table = node.arguments.first?.expression,
              let location = context.location(of: node),
              let path = context.location(of: node, at: .afterLeadingTrivia, filePathMode: .filePath) else {
            throw MacroExpansionErrorMessage("Expected a table at a known source location.")
        }
        return """
            ((\(table.trimmed)) as \(tableType))._verifyCases { casePassed, detail in
                #Testing::expect(casePassed, Testing::Comment(rawValue: detail), sourceLocation: Testing::SourceLocation(
                    fileID: \(location.file), filePath: \(path.file), line: \(location.line), column: \(location.column)
                ))
            }
            """
    }
}
