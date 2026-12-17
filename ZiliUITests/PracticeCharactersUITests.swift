//
//  PracticeCharactersUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Browsing the character syllabus: drill an HSK band into its words and open a word's entry, plus
/// the Missed set's empty state when nothing has been missed.
@Suite(.terminatesApp)
final class PracticeCharactersUITests: ZiliUITestCase {
  @Test
  func `Browse level to word entry`() async throws {
    try await launch()
    try await goToPracticeCharacters()

    // HSK Level 1 always ships; drilling it fills the set with words, and a word opens its entry.
    try await tap(AccessibilityID.characterSetLevel("Level 1"), "The HSK Level 1 tile.")
    try await expect(AccessibilityID.characterWordCell, "The level's words.")
    try await tap(AccessibilityID.characterWordCell, "A word cell.")
    try await expect(AccessibilityID.wordEntry, "The word's entry.")
  }

  @Test
  func `Missed set is empty without misses`() async throws {
    try await launch()
    try await goToPracticeCharacters()

    // With nothing missed, the Missed set drills into its empty state.
    try await tap(AccessibilityID.characterSetMissed, "The Missed set tile.")
    try await expect(AccessibilityID.characterSetEmptyState, "The empty Missed set.")
  }
}
