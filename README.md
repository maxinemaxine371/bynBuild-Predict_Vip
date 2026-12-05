# GoalEdge VIP

Flutter football fixture finder and evidence-led Over 2.5 probability analyser.

## Fixture search
- Searches supported ESPN soccer competitions for the selected calendar date.
- Uses ESPN and configured fallback scoreboard endpoints for fixture discovery.
- Fixture coverage depends on the competition and provider.

## Match analysis (updated)
- Selecting a fixture clears previous expected-goals values so a prior match cannot silently reuse them.
- For selected ESPN fixtures, the analyser requests the previous 28 days of scoreboards for that competition and aggregates each team's goals scored and conceded.
- It blends each team's scoring rate with the opponent's conceding rate, adjusts for home/away, and calculates Over 2.5 probability and the most likely score using independent Poisson distributions.
- If historical score data is missing or insufficient, the app asks the user to enter both expected-goals estimates. It does not silently invent or reuse fixed defaults.
- Optional decimal odds are used to calculate implied probability and model expected return.

## Important limitations
This is a transparent statistical model, not a connected generative-AI service. No AI provider key or secure backend is included in this project. Do not embed a private AI API key in a distributed mobile app. Historical scoreboards do not provide verified xG, injuries, lineups, tactical information, or bookmaker market odds. No prediction is guaranteed.

## Build
Run `flutter pub get`, `flutter analyze`, and `flutter build apk --release` in a complete Flutter Android project with the Android platform folder configured.
