//
//  ZiliUITestCase.swift
//  ZiliUITests
//

// This is a shared base class of test helpers, not a suite with its own tests: its verbs are
// deliberately non-private so subclasses can drive the app through them, and they read best grouped
// by what they do (elements, then navigation) rather than in the rule's property-then-method order.
// swiftlint:disable type_contents_order

import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The base for every Zili UI test. It launches the app in its deterministic `-uiTesting` mode and
/// hides the platform's navigation model behind semantic verbs, so a flow test reads the same on
/// iOS (a tab bar in one window), visionOS (the same tabs, in an ornament beside the window), and
/// macOS (a window per feature).
///
/// Element lookups go through ``el(_:)``, an app-wide identifier query: Zili's accessibility
/// identifiers are unique across the screens that can be on-screen at once, so a flow never has to
/// know which window its element lives in. Navigation verbs only bring the right screen forward —
/// tapping a tab on iOS and visionOS, opening or raising a window on macOS.
///
/// A helper that finds its screen missing throws, ending the test at the first failure rather than
/// letting every later step wait out its own timeout.
@MainActor
class ZiliUITestCase {
  private(set) var app: XCUIApplication!

  init() {}

  /// The deterministic content a launch pre-populates, mirroring the app's `SEED` launch
  /// environment. `favorites` stars a few words; `misses` records a few, so the Missed set and
  /// "Reset All Missed" have something to show.
  enum Seed: String {
    case favorites
    case misses
  }

  /// What the speaking quiz hears, mirroring the app's `SPEECH` launch environment — a test has
  /// no voice, so the app hears a script instead of the microphone.
  enum SpeechScript: String {
    /// Every word said correctly.
    case echo
    /// Every word said wrong.
    case mishear
    /// Recognition fails to get ready the first time, and readies on a retry.
    case unavailableUntilRetried
  }

  /// Whether a launch shows the prompt to download a better Mandarin voice, mirroring the app's
  /// `VOICE_PROMPT` launch environment. Otherwise a test never sees it, whatever voices are
  /// installed.
  enum VoicePrompt: String {
    /// Prompts as a first launch would, forgetting any earlier "Don't Remind Me".
    case fresh
    /// Prompts unless an earlier launch was told "Don't Remind Me".
    case remembered
  }

  /// Launches the app in UI-testing mode and waits until the first screen is ready to drive.
  /// `seed` pre-populates favorites/misses; `failLexiconLoad` forces the load-failure screen so its
  /// retry path can be exercised; `speech` scripts what the speaking quiz hears; `voicePrompt`
  /// lets the voice-download prompt appear.
  @discardableResult
  func launch(
    seed: Set<Seed> = [],
    failLexiconLoad: Bool = false,
    speech: SpeechScript? = nil,
    voicePrompt: VoicePrompt? = nil
  ) async throws -> XCUIApplication {
    let app = XCUIApplication()
    self.app = app
    // Every switch carries a value, including the bare-looking `-uiTesting`. The argument domain
    // reads the token after a `-key` as that key's value, so a valueless switch swallows the switch
    // that follows it and neither takes effect.
    app.launchArguments = ["-uiTesting", "YES"]
    #if os(macOS)
      // A window restored from a previous run occupies the slot a declared scene needs to
      // appear in, so ⌘1 raises nothing and the Dictionary window never arrives. Launching
      // without persisted state is what makes the window deterministic.
      app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
    #endif
    prepareForLaunch()
    if !seed.isEmpty {
      app.launchEnvironment["SEED"] = seed.map(\.rawValue).sorted().joined(separator: ",")
    }
    if failLexiconLoad {
      app.launchEnvironment["FAIL_LEXICON_LOAD"] = "1"
    }
    if let speech {
      app.launchEnvironment["SPEECH"] = speech.rawValue
    }
    if let voicePrompt {
      app.launchEnvironment["VOICE_PROMPT"] = voicePrompt.rawValue
    }
    #if os(macOS)
      // The app's Window scenes don't present reliably at launch, so wait only for the app to come
      // up, then open the Dictionary window deterministically with its ⌘1 shortcut.
      await app.launchAndWaitUntilReady { app in app.menuBars.firstMatch }
      await app.focusWindow(MacWindow.dictionary, openingWith: "1")
      let ready =
        failLexiconLoad
        ? app.descendant(id: AccessibilityID.loadFailureRetry)
        : app.windows[MacWindow.dictionary].searchFields.firstMatch
      // The window is only ready once the lexicon is loaded, which takes far longer than an
      // ordinary element wait — and the File menu's quiz items stay inert until it is.
      try #require(await ready.wait(scaledSeconds: 60), "The app opened its first window.")
    #else
      await app.launchAndWaitUntilReady { app in
        failLexiconLoad
          ? app.descendant(id: AccessibilityID.loadFailureRetry)
          : tabButton(Tab.dictionary)
      }
    #endif
    return app
  }

  /// A seam a subclass can override to configure ``app`` in the moment between its creation and
  /// launch — the App Store captures override it to add promokit's launch arguments. Ordinary flow
  /// tests leave it untouched, so this is a no-op for them.
  func prepareForLaunch() {}

  // MARK: - Elements

  /// An element anywhere in the app by accessibility identifier.
  func el(_ identifier: String) -> XCUIElement {
    app.descendant(id: identifier)
  }

  /// The dictionary's search field — a system control located by kind rather than identifier, since
  /// `.searchable` fields don't carry custom identifiers. Only the Dictionary screen has one.
  var searchField: XCUIElement {
    app.searchFields.firstMatch
  }

  /// Waits for the element with `identifier`, asserts it appeared, then taps it once its frame
  /// settles (see ``tapWhenSettled(_:)``). Returns the element for chaining.
  @discardableResult
  func tap(_ identifier: String, _ message: String = "") async throws -> XCUIElement {
    let element = el(identifier)
    let found = await element.wait()
    try #require(
      found,
      Comment(rawValue: message.isEmpty ? "No element \(identifier) to tap." : message)
    )
    await tapWhenSettled(element)
    return element
  }

  /// Taps `element` once its frame stops moving, so a tap can't race a mid-relayout Form.
  ///
  /// On iOS and macOS, XCUITestKit's
  /// ``XCUIElement/coordinateTapWhenFrameStable(timeout:holdFor:sourceLocation:)`` taps the center
  /// coordinate, which reliably hits combined-accessibility rows and Liquid Glass controls that
  /// report the wrong activation point or `isHittable == false`. visionOS takes the element's own
  /// tap instead: a coordinate press there never selects a `List` row, and its controls report
  /// hit points a tap can trust.
  func tapWhenSettled(_ element: XCUIElement) async {
    #if os(visionOS)
      await element.waitUntilFrameStable()
      element.tap()
    #else
      await element.coordinateTapWhenFrameStable()
    #endif
  }

  /// Taps `tapID` and waits for `destinationID` to appear, tapping once more if it doesn't. After
  /// typing, a soft keyboard swallows the first tap outside the field (it only resigns first
  /// responder), so a tap that should have opened a detail lands as a keyboard dismissal instead;
  /// the second tap then goes through. Use this for any tap that follows text entry.
  @discardableResult
  func tap(_ tapID: String, until destinationID: String, _ message: String = "") async throws
    -> XCUIElement
  {
    let target = el(tapID)
    let found = await target.wait()
    try #require(found, "No element \(tapID) to tap.")
    await tapWhenSettled(target)
    let destination = el(destinationID)
    if await !destination.wait() {
      await tapWhenSettled(target)
    }
    let appeared = await destination.wait()
    try #require(
      appeared,
      Comment(
        rawValue: message.isEmpty
          ? "\(destinationID) never appeared after tapping \(tapID)." : message
      )
    )
    return destination
  }

  /// Taps a comfortably-visible element with `tapID` — one whose center is clear of the top bar and
  /// any bottom keyboard — and waits for `destinationID`, tapping once more if it doesn't appear.
  /// A list's first row can hug the top edge under a search bar, or sit under the keyboard, where a
  /// coordinate tap is silently dropped; a mid-band row is reliably on-screen and hittable.
  @discardableResult
  func tapVisible(_ tapID: String, until destinationID: String, _ message: String = "")
    async throws -> XCUIElement
  {
    let destination = el(destinationID)
    for _ in 0..<2 {
      guard await tapFirstVisible(tapID) else { break }
      if await destination.wait() { return destination }
    }
    let appeared = await destination.wait()
    try #require(
      appeared,
      Comment(
        rawValue: message.isEmpty
          ? "\(destinationID) never appeared after tapping \(tapID)." : message
      )
    )
    return destination
  }

  /// Taps the first element with `identifier` whose center sits in the middle band of the window,
  /// falling back to the first match. Returns whether anything was tapped.
  private func tapFirstVisible(_ identifier: String) async -> Bool {
    let query = app.descendants(matching: .any).matching(identifier: identifier)
    guard await query.firstMatch.wait() else { return false }
    let window = contentFrame
    let band = (window.minY + window.height * 0.15)...(window.minY + window.height * 0.55)
    for element in query.allElementsBoundByIndex
    where element.exists && band.contains(element.frame.midY) {
      await tapWhenSettled(element)
      return true
    }
    await tapWhenSettled(query.firstMatch)
    return true
  }

  /// The frame of the window the app's screens fill. On visionOS the first window is the tab
  /// ornament, not the app's own, so the app element's frame stands in for the window there.
  private var contentFrame: CGRect {
    #if os(visionOS)
      app.frame
    #else
      app.windows.firstMatch.frame
    #endif
  }

  /// Matches an application that is running in the foreground.
  var isForeground: NSPredicate {
    NSPredicate(format: "state == %d", XCUIApplication.State.runningForeground.rawValue)
  }

  /// Taps the round's Next button and waits for the progress pill to move on from the card it
  /// graded (or leave), so the next look at the round finds the following card rather than the
  /// outgoing one's controls. The following card shows its own Next button at once, so the button
  /// leaving is no sign of the move.
  func tapNext() async {
    let progress = el(AccessibilityID.quizProgress)
    let outgoing = Self.progressText(progress)
    el(AccessibilityID.quizNextButton).forceTap()
    guard let outgoing else { return }
    await progress.waitFor(
      NSPredicate { element, _ in
        guard let element = element as? XCUIElement else { return true }
        return Self.progressText(element) != outgoing
      }
    )
  }

  /// The progress pill's label and value, read from one snapshot so the pill leaving mid-read
  /// yields `nil` rather than a failed query; `nil` when it is not on screen.
  private static func progressText(_ progress: XCUIElement) -> String? {
    guard let snapshot = try? progress.snapshot() else { return nil }
    return "\(snapshot.label)\(snapshot.value ?? "")"
  }

  /// Requires an element with `identifier` to appear within the (scaled) timeout.
  @discardableResult
  func expect(_ identifier: String, _ message: String = "") async throws -> XCUIElement {
    let element = el(identifier)
    let appeared = await element.wait()
    try #require(
      appeared,
      Comment(rawValue: message.isEmpty ? "\(identifier) never appeared." : message)
    )
    return element
  }

  /// Requires the text `element` renders to come to begin with `prefix` within the (scaled) timeout.
  ///
  /// Two platform facts shape this. An element carrying an accessibility identifier of its own —
  /// the quiz's progress pill, say — is matched on that identifier, so its text is only readable
  /// once the element is in hand rather than by looking it up. And a `Text` reports its content as
  /// the accessibility label on iOS but as the *value* on macOS, so both are matched.
  func expectText(of element: XCUIElement, beginningWith prefix: String, _ message: String)
    async throws
  {
    let predicate = NSPredicate(
      format: "label BEGINSWITH %@ OR value BEGINSWITH %@",
      prefix,
      prefix
    )
    let alreadyMatches = element.exists && predicate.evaluate(with: element)
    let matched = alreadyMatches ? true : await element.waitFor(predicate)
    try #require(matched, Comment(rawValue: message))
  }

  /// Types `text` into `field`, focusing it first. Bridges the platforms: iOS uses XCUITestKit's
  /// keyboard-aware `clearAndType`; macOS clicks and types. The visionOS simulator types through
  /// its hardware keyboard too — no soft keyboard rises into the app — so it taps and types.
  func type(_ text: String, into field: XCUIElement) async throws {
    let found = await field.wait()
    try #require(found, "Text field to type into.")
    #if os(macOS)
      field.click()
      field.typeText(text)
    #elseif os(visionOS)
      field.tap()
      field.typeText(text)
    #else
      await field.clearAndType(text, app: app)
    #endif
  }

  /// Dismisses the soft keyboard if one is up, so the next tap activates its target instead of just
  /// resigning first responder. A no-op on macOS and visionOS, where typing raises no soft keyboard.
  ///
  /// An iPad's keyboard has a key of its own that hides it, which works where the nav-bar tap and
  /// swipe don't: a search field in a split view's sidebar keeps its keyboard through both.
  func dismissKeyboard() async {
    #if os(iOS)
      guard app.keyboards.firstMatch.exists else { return }
      let hideKey = app.keyboards.buttons[Self.hideKeyboardKey]
      if hideKey.exists {
        hideKey.tap()
        await app.keyboards.firstMatch.assertHidden("The keyboard hides.")
      } else {
        await app.dismissKeyboardStable()
      }
    #endif
  }

  #if os(iOS)
    /// The label of the key that hides an iPad's keyboard.
    private static let hideKeyboardKey = "Hide keyboard"
  #endif

  /// Drags `element` from its trailing edge toward its leading one, to reveal a trailing swipe
  /// action. By coordinate rather than `swipeLeft()`, which asks the app for a hit point a grid
  /// cell does not report.
  ///
  /// There is no macOS counterpart. macOS reveals a swipe action for a two-finger trackpad swipe,
  /// which XCUITest cannot synthesize — a coordinate drag is a click-drag and
  /// `scroll(byDeltaX:deltaY:)` is a scroll-wheel event, and neither moves the cell.
  #if !os(macOS)
    func swipeToReveal(_ element: XCUIElement) {
      let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
      let end = element.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))
      start.press(forDuration: 0.05, thenDragTo: end)
    }
  #endif

  // MARK: - Navigation

  #if os(macOS)
    /// The window titles ``ZiliApp`` declares its scenes with.
    enum MacWindow {
      static let dictionary = "Dictionary"
      static let practiceCharacters = "Reading Characters"
      static let practiceSentences = "Reading Sentences"
      static let practiceTones = "Tones"
      static let practiceGrammar = "Grammar"
      static let practiceSpeaking = "Speaking: Characters"
      static let practiceListeningCharacters = "Listening: Characters"
      static let practiceListeningSentences = "Listening: Sentences"
      static let practiceSpeakingSentences = "Speaking: Sentences"
      static let recognitionQuiz = "Reading Characters Quiz"
      static let drawingQuiz = "Writing Characters Quiz"
      static let listeningQuiz = "Listening Quiz: Sentences"
    }

    /// Chooses `item` from the `submenu` of the menu bar's `menu`, for a window whose menu item has
    /// no shortcut.
    func choose(_ item: String, in submenu: String, fromMenu menu: String) {
      let menuBarItem = app.menuBars.menuBarItems[menu]
      menuBarItem.click()
      let submenuItem = menuBarItem.descendants(matching: .menuItem)[submenu]
      submenuItem.click()
      submenuItem.descendants(matching: .menuItem)[item].click()
    }

    /// Opens the Practice window titled `title` from `item` in the Practice menu's `skill` submenu,
    /// and brings it forward.
    func openPracticeWindow(_ title: String, choosing item: String, in skill: String) async {
      choose(item, in: skill, fromMenu: "Practice")
      await app.focusWindow(title)
    }

  #else
    /// The tab titles ``ContentView`` gives its `TabView`.
    enum Tab {
      static let dictionary = "Dictionary"
      static let practice = "Practice"
      static let quiz = "Quiz"
      static let settings = "Settings"
    }

    /// The button that selects the tab titled `label`. XCUITestKit's tab helpers are iOS-only;
    /// visionOS seats the tabs in an ornament, a window of its own beside the app's, where the
    /// first button with the title is the ornament's, ahead of the title's own nested button.
    func tabButton(_ label: String) -> XCUIElement {
      #if os(visionOS)
        app.buttons[label].firstMatch
      #else
        app.tabButton(label)
      #endif
    }

    /// Selects the tab titled `label` by a center-coordinate tap, which a Liquid Glass tab bar
    /// needs where its buttons report themselves unhittable.
    func tapTab(_ label: String) {
      tabButton(label).forceTap()
    }
  #endif

  /// Opens the app at `link`, the way a widget tap or the Start Review control does.
  ///
  /// On macOS the system delivers the link to the running app. `XCUIApplication.open(_:)` would
  /// attach a second automation session to it, and that stale session can leave later launches in
  /// the same runner unable to receive synthesized keystrokes.
  func follow(link: String) throws {
    let url = try #require(URL(string: link), "A well-formed link.")
    #if os(macOS)
      XCUIDevice.shared.system.open(url)
    #else
      app.open(url)
    #endif
  }

  /// Brings the dictionary forward: the Dictionary tab on iOS, the Dictionary window on macOS.
  func goToDictionary() async {
    #if os(macOS)
      await app.focusWindow(MacWindow.dictionary, openingWith: "1")
    #else
      tapTab(Tab.dictionary)
    #endif
  }

  /// Reaches the Reading Characters browser (the HSK level grid).
  func goToPracticeCharacters() async throws {
    #if os(macOS)
      await app.focusWindow(MacWindow.practiceCharacters, openingWith: "2")
    #else
      try await openPracticeCard(AccessibilityID.practiceCharactersCard, of: "reading")
    #endif
  }

  /// Reaches the Grammar levels.
  func goToPracticeGrammar() async throws {
    #if os(macOS)
      await app.focusWindow(MacWindow.practiceGrammar, openingWith: "4")
    #else
      try await openPracticeCard(AccessibilityID.practiceGrammarCard, of: "reading")
    #endif
  }

  /// Reaches the Tones grid.
  func goToPracticeTones() async throws {
    #if os(macOS)
      await app.focusWindow(MacWindow.practiceTones, openingWith: "5")
    #else
      try await openPracticeCard(AccessibilityID.practiceTonesCard, of: "speaking")
    #endif
  }

  /// Opens speaking practice onto its configuration form.
  func openSpeakingPracticeConfiguration() async throws {
    #if os(macOS)
      await app.focusWindow(MacWindow.practiceSpeaking, openingWith: "6")
    #else
      try await openPracticeCard(AccessibilityID.practiceSpeakingCard, of: "speaking")
    #endif
    try await expectConfigurationForm()
  }

  /// Reaches the Reading Sentences browser (the Favorites and Missed sets).
  func goToPracticeSentences() async throws {
    #if os(macOS)
      await app.focusWindow(MacWindow.practiceSentences, openingWith: "3")
    #else
      try await openPracticeCard(AccessibilityID.practiceSentencesCard, of: "reading")
    #endif
  }

  /// Opens a recognition (flashcard) quiz onto its configuration form.
  func openRecognitionQuizConfiguration() async throws {
    #if os(macOS)
      app.typeKey("n", modifierFlags: .command)
    #else
      try await openQuizCard(AccessibilityID.quizRecognitionCard)
    #endif
    try await expectConfigurationForm()
  }

  /// Opens a drawing quiz onto its configuration form. Skips the calling test on visionOS, where
  /// the Quiz tab leaves the drawing quiz out: finger-drawing has no fit for eye-and-pinch input.
  func openDrawingQuizConfiguration() async throws {
    #if os(macOS)
      app.typeKey("n", modifierFlags: [.command, .shift])
    #elseif os(visionOS)
      try Test.cancel("visionOS has no drawing quiz.")
    #else
      try await openQuizCard(AccessibilityID.quizDrawingCard)
    #endif
    try await expectConfigurationForm()
  }

  /// Opens a listening quiz onto its configuration form.
  func openListeningQuizConfiguration() async throws {
    #if os(macOS)
      app.typeKey("n", modifierFlags: [.command, .option])
    #else
      try await openQuizCard(AccessibilityID.quizListeningCard, of: "listening")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens a speaking quiz onto its configuration form.
  func openSpeakingQuizConfiguration() async throws {
    #if os(macOS)
      app.typeKey("n", modifierFlags: [.command, .control])
    #else
      try await openQuizCard(AccessibilityID.quizSpeakingCard, of: "speaking")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens a quiz on picking words out by ear onto its configuration form.
  func openListeningCharactersQuizConfiguration() async throws {
    #if os(macOS)
      choose("Characters", in: "New Listening Quiz", fromMenu: "Quiz")
    #else
      try await openQuizCard(AccessibilityID.quizListeningCharactersCard, of: "listening")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens practice at picking words out by ear onto its configuration form.
  func openListeningCharactersPracticeConfiguration() async throws {
    #if os(macOS)
      await openPracticeWindow(
        MacWindow.practiceListeningCharacters,
        choosing: "Characters",
        in: "Listening"
      )
    #else
      try await openPracticeCard(AccessibilityID.practiceListeningCharactersCard, of: "listening")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens practice at hearing sentences and typing them back onto its configuration form.
  func openListeningSentencesPracticeConfiguration() async throws {
    #if os(macOS)
      await openPracticeWindow(
        MacWindow.practiceListeningSentences,
        choosing: "Sentences",
        in: "Listening"
      )
    #else
      try await openPracticeCard(AccessibilityID.practiceListeningSentencesCard, of: "listening")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens a quiz on reading sentences aloud onto its configuration form.
  func openSpeakingSentencesQuizConfiguration() async throws {
    #if os(macOS)
      choose("Sentences", in: "New Speaking Quiz", fromMenu: "Quiz")
    #else
      try await openQuizCard(AccessibilityID.quizSpeakingSentencesCard, of: "speaking")
    #endif
    try await expectConfigurationForm()
  }

  /// Opens practice at saying sentences back onto its configuration form.
  func openSpeakingSentencesPracticeConfiguration() async throws {
    #if os(macOS)
      await openPracticeWindow(
        MacWindow.practiceSpeakingSentences,
        choosing: "Sentences",
        in: "Speaking"
      )
    #else
      try await openPracticeCard(AccessibilityID.practiceSpeakingSentencesCard, of: "speaking")
    #endif
    try await expectConfigurationForm()
  }

  #if !os(macOS)
    /// How long a tab's first level is given to show a mode's card before its skill's card is
    /// tapped instead.
    private static let firstLevelTimeout: TimeInterval = 2

    /// Opens a Practice mode from its card: the card of its skill first, when the skill has several
    /// modes, then the mode's own.
    private func openPracticeCard(_ identifier: String, of skill: String? = nil) async throws {
      tapTab(Tab.practice)
      try await openCard(identifier, of: skill, in: "practice")
    }

    /// Opens a quiz from its card: the card of its skill first, when the skill has several quizzes,
    /// then the quiz's own.
    private func openQuizCard(_ identifier: String, of skill: String? = nil) async throws {
      tapTab(Tab.quiz)
      try await openCard(identifier, of: skill, in: "quiz")
    }

    /// Taps the mode's card, reaching it through its skill's card when it isn't on the tab's first
    /// level — a skill with a single mode shows that mode's card there instead of its own.
    private func openCard(_ identifier: String, of skill: String?, in tab: String) async throws {
      if let skill {
        let skillCard = AccessibilityID.skillCard(skill, in: tab)
        if await firstLevelShows(skillCard, insteadOf: identifier) {
          try await tapCard(skillCard, "The \(skill) card.")
        }
      }
      try await tapCard(identifier, "The \(identifier) card.")
    }

    /// Whether the tab's first level shows the skill's card rather than the mode's own: the skill's
    /// card is already there, or the mode's doesn't appear in time.
    private func firstLevelShows(_ skillCard: String, insteadOf mode: String) async -> Bool {
      if el(skillCard).exists { return true }
      return await !el(mode).wait(timeout: Self.firstLevelTimeout)
    }

    private func tapCard(_ identifier: String, _ message: String) async throws {
      let card = try await expect(identifier, message)
      #if os(visionOS)
        await tapWhenSettled(card)
      #else
        await tapClearOfTabBar(card)
      #endif
    }
  #endif

  #if os(iOS)
    /// Taps the middle of the part of `card` the floating tab bar leaves uncovered. The bar overlaps
    /// the last card: on a short phone the cards scroll, and scrolling to the end lifts the card
    /// clear; on a tall one they fit and can't scroll, so only the card's top shows above the bar.
    private func tapClearOfTabBar(_ card: XCUIElement) async {
      await card.waitUntilFrameStable()
      if card.frame.maxY > tabBarTop {
        app.scrollViews.firstMatch.swipeUp()
        await card.waitUntilFrameStable()
      }
      let frame = card.frame
      let uncovered = min(frame.maxY, tabBarTop) - frame.minY
      card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: uncovered / 2 / frame.height))
        .tap()
    }

    /// Where the tab bar begins, or the window's bottom edge when there's no tab bar.
    private var tabBarTop: CGFloat {
      let tabBar = app.tabBars.firstMatch
      return tabBar.exists ? tabBar.frame.minY : app.windows.firstMatch.frame.maxY
    }
  #endif

  /// Asserts a quiz configuration form came up, by its Start button. A visionOS window or the iPhone
  /// Duo's outer display is too short for the taller forms, and a form leaves a row it hasn't
  /// scrolled to out of the accessibility tree, so a Start that doesn't turn up is scrolled to.
  private func expectConfigurationForm() async throws {
    let start = el(AccessibilityID.quizStartButton)
    #if os(visionOS)
      if await !start.wait() {
        scrollForm(toward: start)
      }
    #elseif os(iOS)
      if await !start.wait() {
        await app.scrollToElement(start)
      }
    #endif
    let shown = await start.wait()
    try #require(shown, "The quiz configuration form.")
  }

  #if os(visionOS)
    /// The most swipes ``scrollForm(toward:)`` spends looking for an element.
    private static let formSwipeLimit = 5

    /// Swipes the on-screen form up until `element` enters the accessibility tree. The swipe goes
    /// to the form itself: visionOS refuses a gesture addressed to the app as a whole, as there is
    /// no one scene to deliver it to, so XCUITestKit's app-wide scrolling cannot run there.
    private func scrollForm(toward element: XCUIElement) {
      let form = app.collectionViews.firstMatch
      for _ in 0..<Self.formSwipeLimit where !element.exists {
        form.swipeUp()
      }
    }
  #endif

  /// Reaches Settings: the Settings tab on iOS, the Settings window (⌘,) on macOS.
  func goToSettings() async throws {
    #if os(macOS)
      app.typeKey(",", modifierFlags: .command)
    #else
      tapTab(Tab.settings)
    #endif
    try await expect(AccessibilityID.settingsScriptPicker, "The Settings screen.")
  }

  /// Starts the quiz from its configuration form and waits for the first card's progress pill.
  /// The form-dismiss transition can swallow the first Start tap, leaving a passive wait to time
  /// out on a quiz that never dealt; when the pill doesn't appear,
  /// ``XCUIElement/tap(untilExists:using:timeout:)`` re-taps with escalating force until it does,
  /// stopping once Start has navigated away.
  func startQuiz() async throws {
    try await tapStart()
    let progress = el(AccessibilityID.quizProgress)
    if await progress.wait() { return }
    let dealt = await el(AccessibilityID.quizStartButton).tap(
      untilExists: progress,
      using: XCUIElement.TapStrategy.escalating
    )
    try #require(dealt, "The quiz deals its first card.")
  }

  /// Taps the configuration form's Start button, without waiting for a card — for a quiz that may
  /// stop short of dealing one.
  func tapStart() async throws {
    await revealStartButton()
    try await tap(AccessibilityID.quizStartButton, "Start Quiz.")
  }

  /// Scrolls a quiz configuration form so its foot-pinned Start button clears the bottom tab bar.
  /// A taller form (the recognition quiz's extra study-mode section) leaves Start under the tab
  /// bar, where a center-coordinate tap would land on the tab bar rather than the button;
  /// ``XCUIApplication/scrollIntoSafeBand(_:in:topFraction:bottomFraction:maxAttempts:)`` nudges it
  /// into the band clear of the floating bars. A no-op on macOS and visionOS, which have no bottom
  /// tab bar to clear.
  private func revealStartButton() async {
    #if os(iOS)
      await app.scrollIntoSafeBand(el(AccessibilityID.quizStartButton))
    #endif
  }
}

// swiftlint:enable type_contents_order
