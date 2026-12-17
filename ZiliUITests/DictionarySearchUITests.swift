//
//  DictionarySearchUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Looking a word up: search the whole lexicon, then open a result's full entry — plus the
/// empty-search and no-results states that book-end it, and finding a character by its radical.
///
/// This flow is the proof-of-concept for the ``Page`` layer: it drives the app through
/// ``DictionaryPage`` rather than raw accessibility identifiers. The remaining flows still call
/// ``ZiliUITestCase``'s verbs directly and are a follow-up migration.
@Suite(.terminatesApp)
final class DictionarySearchUITests: ZiliUITestCase {
  @Test
  func `Search finds a word and opens its entry`() async throws {
    try await launch()
    let dictionary = await DictionaryPage.open(self)

    // Before typing, the dictionary shows its "search the dictionary" prompt.
    try await dictionary.expectPreSearchPrompt()

    try await dictionary.search("hao")

    // A ranked result appears; opening one shows the word's full entry.
    try await dictionary.expectResults()
    let entry = try await dictionary.openFirstResult()
    try await entry.expectVisible()
  }

  @Test
  func `Search with no matches shows the empty state`() async throws {
    try await launch()
    let dictionary = await DictionaryPage.open(self)

    try await dictionary.search("zzzzzzzz")

    try await dictionary.expectNoResults()
  }

  @Test
  func `Radical index opens a character`() async throws {
    try await launch()
    let dictionary = await DictionaryPage.open(self)

    // 人 is radical 9, listed among the two-stroke radicals near the top of the index.
    let entry = try await dictionary.openFirstCharacter(withRadical: "9")
    try await entry.expectVisible()
  }
}
