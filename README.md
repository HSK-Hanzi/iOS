# Zili 字里

[![CI](https://github.com/HSK-Hanzi/iOS/actions/workflows/ci.yml/badge.svg)](https://github.com/HSK-Hanzi/iOS/actions/workflows/ci.yml)
[![Linters](https://github.com/HSK-Hanzi/iOS/actions/workflows/lint.yml/badge.svg)](https://github.com/HSK-Hanzi/iOS/actions/workflows/lint.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%20%7C%20macOS%20%7C%20visionOS-lightgrey.svg)](https://developer.apple.com/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Zili is an iOS, macOS, and visionOS SwiftUI app for learning to read and write
Chinese, organized around the HSK vocabulary levels.

## What It Is

Learning Chinese means drilling thousands of characters and words across several
skills at once — recognizing Hanzi, recalling pinyin and tones, understanding
meaning, hearing the spoken language, and writing the strokes in the correct
order. Most study tools cover only a slice of this.

Zili brings those skills together. You configure your HSK level and exactly how
you want to study, then work through interlocking modes:

- **Flashcards** drill in whichever direction and skill you choose —
  English↔Chinese, pinyin or Hanzi, pronunciation or strokes — with a physical
  card-flip reversal animation.
- **A dictionary** presents information-rich, well-typeset entries with tappable
  links; tap any Hanzi phrase anywhere in the app to see its pinyin and
  definition as a tooltip and jump to its entry.
- **Stroke-order practice** animates each character and, in test mode, marks
  your strokes red or green based on correct order and direction, with animated
  hints when you slip.
- **Practice** surfaces example sentences and conversations drawn from HSK
  material.
- **Quizzes** include a writing mode (draw the character you're shown) and a
  listening mode (transcribe a spoken sentence's pinyin).

## Requirements

Zili is written in Swift 6 and targets iOS 27, macOS 27, and visionOS 27.

## Development

The Xcode project defines three targets:

- **Zili** — the application, buildable and runnable on iOS, macOS, and visionOS.
- **ZiliTests** — the unit test suite.
- **ZiliUITests** — the end-to-end UI test suite, written with Swift Testing and
  built on [XCUITestKit](https://github.com/RISCfuture/XCUITestKit). It needs
  Xcode 27.3 or later.

### Data submodules

The app's source data lives in two git submodules under `Data/`:

- **`Data/Open`** — openly licensed data, in a public repository.
- **`Data/Proprietary`** — licensed data, in a private repository.

Builds fall back to open-only data when `Data/Proprietary` is absent, so the app
still builds and the test suite still runs with just the public submodule
checked out. This is how CI runs, and why outside pull requests — which cannot
access private repositories or secrets — pass.

### Data resources

A **Copy Data Resources** build phase runs `Tools/generate_db.py`, which
converts the bundled property lists into prebuilt SQLite databases (dictionary,
frequency, strokes, and character stores). The app queries these lazily at
runtime rather than parsing large plists into memory.

### App Store media

[XCUIPromoKit](https://github.com/RISCfuture/XCUIPromoKit) captures and renders
the listing's media from `promo/`, through the **Promo** test plan: run
`pnpm install` there once, then `fastlane screenshots`,
`fastlane mac_screenshots`, `fastlane preview` or `fastlane creative_assets`.
They build with the selected Xcode, which must be 27.3 or later: the capture
tests are Swift Testing UI tests, and the iPhone Duo simulator needs 27.1.
`promo/storyboard.json` and `promo/brand.css` set how they look.

### Crash reporting

[Sentry](https://sentry.io) is wired in for exception and crash reporting.

## Disclaimer

Zili is an independent study aid. It is not affiliated with, endorsed by, or
sponsored by HSK, Hanban, or any official Chinese-language testing body.
