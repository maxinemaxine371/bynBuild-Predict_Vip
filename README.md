# GoalEdge VIP

Flutter app for estimating Over 2.5 goals probability with a transparent independent Poisson model.

## Build
Push this repository to GitHub. The workflow at `.github/workflows/build.yml` runs on push or manually through Actions > Build Android APK > Run workflow. Download the `GoalEdge-VIP-APK` artifact.

## Important limitation
This initial build does not fetch live fixtures, form, xG, team news, lineups, or bookmaker prices. Enter evidence-based home and away expected-goals estimates and current decimal odds to calculate the model probability and estimated value. Live automated analysis requires a licensed football data provider/API and its API key; no fake key is included.
