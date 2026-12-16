//
//  WordEntryPage.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// A word's full entry, reached from a dictionary result or a practice word cell. Exposes the
/// favorite toggle and the example sentences, and asserts the entry is on screen.
struct WordEntryPage: Page {
  #if os(macOS)
    /// How far one scroll of the entry moves it.
    private static let scrollStep: CGFloat = 400
  #endif

  #if !os(iOS)
    /// How many scrolls of the entry it takes at most to reach an example.
    private static let scrollLimit = 10
  #endif

  let test: ZiliUITestCase

  /// The star that adds or removes the word from Favorites.
  var favoriteToggle: XCUIElement {
    el(AccessibilityID.wordFavoriteToggle)
  }

  /// Asserts the entry is showing.
  @discardableResult
  func expectVisible() async throws -> XCUIElement {
    try await test.expect(AccessibilityID.wordEntry, "The word's entry.")
  }

  /// Toggles the word's favorite state.
  func toggleFavorite() async throws {
    try await test.tap(AccessibilityID.wordFavoriteToggle, "The favorite toggle.")
  }

  /// Scrolls down to the word's example sentences, opens the first, and waits for its detail.
  ///
  /// iOS brings the example into view with XCUITestKit's `makeVisible(element:)`, which drags the
  /// entry and asks whether the example is hittable. macOS scroll views move by scroll-wheel events
  /// rather than drags, and visionOS cannot answer hittability for an element mid-scroll, so both
  /// scroll the entry by hand and read frames until the example is in view.
  @discardableResult
  func openFirstExample() async throws -> XCUIElement {
    let example = test.app.descendants(matching: .any)
      .matching(identifier: AccessibilityID.sentenceRow).firstMatch
    let found = await example.wait()
    try #require(found, "The word's example sentences.")
    let entry = test.app.scrollViews
      .containing(.any, identifier: AccessibilityID.sentenceRow).firstMatch
    #if os(iOS)
      await entry.makeVisible(element: example)
    #else
      for _ in 0..<Self.scrollLimit where !isInView(example, of: entry) {
        #if os(macOS)
          entry.scroll(byDeltaX: 0, deltaY: -Self.scrollStep)
        #else
          entry.swipeUp()
        #endif
        await example.waitUntilFrameStable()
      }
    #endif
    await test.tapWhenSettled(example)
    return try await test.expect(AccessibilityID.sentenceDetail, "The example's detail.")
  }

  #if !os(iOS)
    /// Whether the middle of `example` lies within `scrollView`. Reads frames rather than asking for
    /// hittability, which an element mid-scroll cannot answer.
    private func isInView(_ example: XCUIElement, of scrollView: XCUIElement) -> Bool {
      scrollView.frame.contains(CGPoint(x: example.frame.midX, y: example.frame.midY))
    }
  #endif
}
