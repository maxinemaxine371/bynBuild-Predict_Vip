# GoalEdge VIP

Flutter Over 2.5 goals probability analyser with upcoming fixture discovery.

## Fixture discovery

The app queries ESPN public soccer scoreboard endpoints for a seven-day window across the competitions configured in `lib/main.dart`. Requests are throttled into small batches to reduce rate limiting, and the app retries through an alternate ESPN API host when the primary host fails. Select a date, search the returned teams/competition, and tap a fixture to populate its teams, competition and local kick-off time. Internet access is required. ESPN endpoints and coverage can change; no public feed guarantees every competition or fixture worldwide. If every provider endpoint is unavailable, the app displays a useful error and retains manual team entry.

## Prediction model

The app calculates Over 2.5 probability using an independent Poisson model from the home and away expected-goals (lambda) values entered by the user. Fixture discovery does not supply reliable pre-match xG or verified injuries, lineups, form or odds, so those values are not fabricated or silently inferred.

## Build

The GitHub Actions workflow generates the Android platform, adds INTERNET permission, and builds a release APK.


## Build reliability

The GitHub Actions workflow enables Gradle dependency caching, detects either Groovy (`settings.gradle`) or Kotlin DSL (`settings.gradle.kts`)
and adds Google's Maven Central mirror ahead of each Maven Central declaration, and retries release builds with exponential backoff. This helps
recover from transient HTTP 429 (rate-limit) responses from Maven Central.
A remote repository outage or persistent rate limit can still prevent a build;
the workflow reports the final Gradle error rather than masking it.
