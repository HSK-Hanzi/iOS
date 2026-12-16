//
//  PracticeSentencesPage.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Reading Sentences: the learner's Favorites and Missed sets, each drilling into its sentence rows
/// or its empty state, and the open sentence's detail, whose words can be looked up.
struct PracticeSentencesPage: Page {
  #if os(macOS)
    /// How long the pointer rests on a word before its peek is drawn and settled.
    private static let peekDelay: TimeInterval = 1
  #endif

  /// How long a tapped peek's popover takes to finish growing out of its word. Its elements exist
  /// from the start of that, so finding them doesn't mean the popover is drawn whole.
  private static let peekPresentation: TimeInterval = 0.6

  /// The identifier UIKit gives a navigation bar's back button.
  private static let backButton = "BackButton"

  let test: ZiliUITestCase

  /// Reaches the Favorites and Missed sets (its Practice card on iOS, its window on macOS).
  @discardableResult
  static func open(_ test: ZiliUITestCase) async throws -> Self {
    try await test.goToPracticeSentences()
    return Self(test: test)
  }

  /// Drills into the built-in Missed set.
  func openMissed() async throws {
    try await test.tap(AccessibilityID.sentenceSetMissed, "The Missed set.")
  }

  /// Taps `word` in the open sentence and waits for its peek, with its reading and meaning, to be
  /// drawn in full.
  func lookUp(_ word: String) async throws {
    let element = try await wordInSentence(word)
    await test.tapWhenSettled(element)
    try await test.expect(AccessibilityID.wordPeekOpenEntry, "The peek of \(word).")
    try await Task.sleep(for: .seconds(Self.peekPresentation))
  }

  #if os(macOS)
    /// Rests the pointer on `word` in the open sentence until its peek shows the reading and
    /// meaning. Unlike the tapped peek, a popover in a window of its own, this one is drawn inside
    /// the sentence's window.
    func peek(_ word: String) async throws {
      try await wordInSentence(word).hover()
      try await Task.sleep(for: .seconds(Self.peekDelay))
    }
  #endif

  /// `word` in the open sentence, matched by its exact label app-wide rather than under the detail
  /// view: on macOS a peek rebuilds that subtree as the pointer moves in, and a sentence row
  /// elsewhere is labeled with the whole sentence, never with one word of it. The back button is
  /// left out, as it is labeled with the screen it returns to, which for a sentence opened from a
  /// word's entry is that word.
  private func wordInSentence(_ word: String) async throws -> XCUIElement {
    let element = test.app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier != %@", Self.backButton))[word].firstMatch
    let found = await element.wait()
    try #require(found, Comment(rawValue: "\(word) in the sentence."))
    return element
  }

  /// Switches VoiceOver on and walks it forward `stops` times from wherever it lands, returning
  /// what it says at each stop.
  func utterancesWalkingForward(stops: Int) throws -> [String] {
    try VoiceOverSession.walk(stops: stops)
  }

  /// Asserts the set's empty state.
  @discardableResult
  func expectEmptyState() async throws -> XCUIElement {
    try await test.expect(AccessibilityID.sentenceListEmptyState, "The set's empty state.")
  }
}
