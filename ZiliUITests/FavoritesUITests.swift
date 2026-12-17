//
//  FavoritesUITests.swift
//  ZiliUITests
//

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The favorites set in Reading Characters: seeded favorites show as word cells, a cell can be
/// swiped away one at a time, Clear All empties the set through its confirm-first dialog, and an
/// unseeded run lands straight on the empty state.
@Suite(.terminatesApp)
final class FavoritesUITests: ZiliUITestCase {
  @Test
  func `Seeded favorites appear then clear`() async throws {
    try await launch(seed: [.favorites])
    try await goToPracticeCharacters()

    try await tap(AccessibilityID.characterSetFavorites, "The Favorites set.")
    try await expect(AccessibilityID.characterWordCell, "The seeded favorites show as word cells.")

    try await tap(AccessibilityID.characterSetClearAll, "Clear All raises the confirm dialog.")
    try await confirmClearAll()

    try await expect(AccessibilityID.characterSetEmptyState, "Clearing empties the favorites set.")
  }

  /// A word cell is not a list row, so its swipe action hangs off `swipeActionsContainer()`. That
  /// the revealed button is reachable at all is the thing worth asserting.
  ///
  /// iOS only. macOS reveals a swipe action for a two-finger trackpad swipe, and XCUITest has no
  /// way to synthesize one: a coordinate drag is a click-drag, and `scroll(byDeltaX:deltaY:)` is a
  /// scroll-wheel event. Both leave the cell unmoved with no action in the accessibility tree, so
  /// the macOS side of this is a manual check rather than a silently passing test.
  #if !os(macOS)
    @Test
    func `Swiping a word cell unstars it`() async throws {
      try await launch(seed: [.favorites])
      try await goToPracticeCharacters()

      try await tap(AccessibilityID.characterSetFavorites, "The Favorites set.")
      let cells = app.descendants(matching: .any)
        .matching(identifier: AccessibilityID.characterWordCell)
      let shown = await cells.firstMatch.wait()
      try #require(shown, "The seeded favorites show as word cells.")
      let seededCount = cells.count

      swipeToReveal(cells.firstMatch)
      let unstar = el(AccessibilityID.characterWordUnstar)
      let revealed = await unstar.wait()
      try #require(revealed, "Swiping a word cell reveals Unfavorite.")
      unstar.forceTap()

      let remaining = await cells.firstMatch.wait()
      try #require(
        remaining,
        "The rest of the favorites stay — this unstars one word, not the set."
      )
      #expect(cells.count == seededCount - 1, "The swiped word is gone.")
    }
  #endif

  @Test
  func `Favorites are empty without seed`() async throws {
    try await launch()
    try await goToPracticeCharacters()

    try await tap(AccessibilityID.characterSetFavorites, "The Favorites set.")

    try await expect(AccessibilityID.characterSetEmptyState, "An unseeded run has no favorites.")
  }

  /// Taps the "Clear All" button inside the confirmation dialog. The dialog's confirm button carries
  /// no identifier and shares its "Clear All" label with the toolbar button that raised it, so it's
  /// resolved by label while excluding that toolbar button by its identifier.
  private func confirmClearAll() async throws {
    let confirm = app.buttons
      .matching(
        NSPredicate(
          format: "label == %@ AND identifier != %@",
          "Clear All",
          AccessibilityID.characterSetClearAll
        )
      )
      .firstMatch
    let found = await confirm.wait()
    try #require(found, "The Clear All confirmation button.")
    confirm.forceTap()
  }
}
