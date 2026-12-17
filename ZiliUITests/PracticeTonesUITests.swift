//
//  PracticeTonesUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Practicing tones: choosing a tone pair from the grid lists its words, and a word opens its entry.
@Suite(.terminatesApp)
final class PracticeTonesUITests: ZiliUITestCase {
  @Test
  func `Choose pair to word entry`() async throws {
    try await launch()
    try await goToPracticeTones()

    // Low-then-falling words (准备, 午饭) are taught in the first two levels of every standard.
    try await tap(AccessibilityID.tonePairCell(3, 4), "The low-then-falling cell.")
    try await expect(AccessibilityID.tonePairPlayAll, "The pair's word list.")
    try await tap(AccessibilityID.tonePairWord, "A word said with the pair.")
    try await expect(AccessibilityID.wordEntry, "The word's entry.")
  }
}
