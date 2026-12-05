# GoalEdge VIP — Match Centre redesign

This build updates the Flutter interface to follow the supplied reference screenshot:
- Dark navy theme with teal accents
- Date strip and match filters
- Fixture feed grouped by competition
- Match cards with kickoff/status and a direct route into match analysis
- Home, analysis, calendar, statistics, profile and VIP screens

Fixture retrieval and the existing statistical Over 2.5 analysis flow are retained. The UI does not fabricate predicted scores: a score is shown on a fixture card only after that selected fixture has actually been analysed in the current session.

## Build
The GitHub Actions workflow generates the Android platform files and builds the APK. Open this folder as a Flutter project or push it to GitHub and run the Android build workflow.

## Current limitations
- VIP is a presentation screen only; no payment is processed.
- Profile is a guest placeholder; there is no account backend.
- Statistics are session-only, not historical betting records.
- Match analysis remains a statistical Poisson model based on available recent score data, not a connected generative-AI service.
