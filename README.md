# GoalEdge VIP

Flutter Over 2.5 goals probability analyser with upcoming fixture discovery.

## Fixture discovery

The app queries ESPN public soccer scoreboard endpoints for a seven-day window across the competitions configured in `lib/main.dart`. Requests are throttled into small batches, retried on transient failures and HTTP rate limits, and retried through an alternate ESPN API host when the primary host fails. The parser validates the scoreboard event list and skips malformed individual events without discarding valid matches. The app distinguishes network/rate-limit failures from unrecognised response formats. ESPN endpoints and coverage can change; no public feed guarantees every competition or fixture worldwide. If every provider endpoint is unavailable, the app retains manual team entry.

## Prediction model

The app calculates Over 2.5 probability using an independent Poisson model from the home and away expected-goals (lambda) values entered by the user. Fixture discovery does not supply reliable pre-match xG or verified injuries, lineups, form or odds, so those values are not fabricated or silently inferred.

## Build

GitHub Actions generates the Android platform with Flutter, verifies that either Groovy or Kotlin Gradle settings and app build files exist, adds INTERNET and network-state permissions, resolves dependencies, analyzes Dart code, and builds a release APK.

The workflow deliberately does not edit Gradle settings to inject a Maven mirror. The previous repository-configuration step failed because it assumed a settings file existed at a fixed path. Standard Flutter-generated Maven repositories are retained, and transient repository failures are handled by retrying the release build with exponential backoff.
