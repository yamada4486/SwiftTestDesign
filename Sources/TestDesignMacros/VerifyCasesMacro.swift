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
    static var reportLabel: TokenSyntax? { get }
}

enum VerifyRulesMacro: VerifyCasesMacro {
    static let tableType: TypeSyntax = "TestDesign::RuleTable"
    static let reportLabel: TokenSyntax? = nil
}

enum VerifyTransitionsMacro: VerifyCasesMacro {
    static let tableType: TypeSyntax = "TestDesign::TransitionTable"
    static let reportLabel: TokenSyntax? = .identifier("report")
}

extension VerifyCasesMacro {
    static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> ExprSyntax {
        var arguments = node.arguments
        guard let table = arguments.first,
              let location = context.location(of: node),
              let path = context.location(of: node, at: .afterLeadingTrivia, filePathMode: .filePath) else {
            throw MacroExpansionErrorMessage("Expected a table at a known source location.")
        }
        let report: ExprSyntax = """
            { casePassed, detail in
                #Testing::expect(casePassed, Testing::Comment(rawValue: detail), sourceLocation: Testing::SourceLocation(
                    fileID: \(location.file), filePath: \(path.file), line: \(location.line), column: \(location.column)
                ))
            }
            """
        arguments[arguments.startIndex] = LabeledExprSyntax(
            label: reportLabel,
            colon: reportLabel == nil ? nil : .colonToken(),
            expression: report,
            trailingComma: table.trailingComma
        )
        let method: ExprSyntax = "((\(table.expression.trimmed)) as \(tableType))._verifyCases"
        return ExprSyntax(FunctionCallExprSyntax(
            calledExpression: method,
            leftParen: .leftParenToken(),
            arguments: arguments,
            rightParen: .rightParenToken(),
            trailingClosure: node.trailingClosure,
            additionalTrailingClosures: node.additionalTrailingClosures
        ))
    }
}
