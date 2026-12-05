# GoalEdge VIP

Flutter Over 2.5 goals probability analyser with upcoming fixture discovery.

## Fixture discovery

The app queries ESPN's public soccer scoreboard endpoints for a seven-day window across the competitions configured in `lib/main.dart`. Select a date, search the returned teams/competition, and tap a fixture to populate its teams, competition and local kick-off time. Internet access is required. ESPN's public, undocumented endpoints and coverage can change; not every competition or fixture worldwide is guaranteed to be listed.

## Prediction model

The app calculates Over 2.5 probability using an independent Poisson model from the home and away expected-goals (lambda) values entered by the user. Fixture discovery does not supply reliable pre-match xG or verified injuries, lineups, form or odds, so those values are not fabricated or silently inferred.

## Build

The GitHub Actions workflow generates the Android platform, adds INTERNET permission, and builds a release APK.
