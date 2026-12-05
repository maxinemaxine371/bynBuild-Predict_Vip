# GoalEdge VIP

Flutter Over 2.5 goals probability analyser with date-based football fixture discovery.

## Fixture discovery

Choose a calendar date, then search the downloaded fixtures by team or competition. Typing in the search box filters the matches immediately; tap a match to populate the home team, away team, competition and local kick-off time.

The app requests the selected date (not a seven-day range) across the configured competitions. It tries ESPN's public soccer scoreboard, ESPN's alternate hostname, and then a secondary public football scoreboard service (`worldcup26.ir`). The app sends a descriptive User-Agent, limits concurrency to four requests, retries transient timeouts and HTTP 429/5xx responses, and accepts several common fixture JSON shapes. Each displayed fixture identifies its source.

These are public, unofficial feeds. Coverage, availability and rate limits can change; no free source guarantees every league or match worldwide. If all feeds fail, the app shows provider-specific failure categories rather than claiming that ESPN alone is the only source. Internet access is required.

## Prediction model

The app calculates Over 2.5 probability using an independent Poisson model from the home and away expected-goals (lambda) values entered by the user. Fixture discovery does not supply reliable pre-match xG or verified injuries, lineups, form or odds, so those values are not fabricated or silently inferred.

## Build

The GitHub Actions workflow generates the Android platform, adds INTERNET and ACCESS_NETWORK_STATE permissions, and builds a release APK. The Flutter SDK is installed by the workflow.

## About

The in-app About dialog identifies the developer as **Austin Max**.
