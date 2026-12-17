//
//  PracticeGrammarUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Practicing grammar: a level lists its grammar points, and a point opens to its explanation and
/// example sentences, one of which opens to its detail.
@Suite(.terminatesApp)
final class PracticeGrammarUITests: ZiliUITestCase {
  @Test
  func `Choose point to example sentence`() async throws {
    try await launch()
    try await goToPracticeGrammar()

    try await tap(AccessibilityID.grammarLevel(1), "The HSK 3.0 Level 1 tile.")
    try await tap(AccessibilityID.grammarPoint, "A level 1 grammar point.")
    try await tap(AccessibilityID.sentenceRow, "An example of the point.")
    try await expect(AccessibilityID.sentenceDetail, "The example's detail.")
  }
}
