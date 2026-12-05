import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const GoalEdgeApp());

class GoalEdgeApp extends StatelessWidget {
  const GoalEdgeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'GoalEdge VIP',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF16A36A),
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: const Color(0xFF0B1220),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF1B293D),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            labelStyle: const TextStyle(color: Colors.white70),
          ),
        ),
        home: const AnalyzerPage(),
      );
}

class Fixture {
  final String id;
  final String home;
  final String away;
  final String competition;
  final DateTime kickoff;
  final String status;
  final String source;
  final String leagueId;

  const Fixture({
    required this.id,
    required this.home,
    required this.away,
    required this.competition,
    required this.kickoff,
    required this.status,
    required this.source,
    required this.leagueId,
  });

  factory Fixture.fromJson(Map<String, dynamic> event, String league, {String source = 'ESPN'}) {
    String pick(Map map, List<String> keys) {
      for (final key in keys) {
        final value = map[key];
        if (value != null && value.toString().trim().isNotEmpty) return value.toString();
      }
      return '';
    }

    final competitions = event['competitions'] as List<dynamic>? ?? const [];
    final competition = competitions.isNotEmpty && competitions.first is Map
        ? Map<String, dynamic>.from(competitions.first as Map)
        : <String, dynamic>{};
    final competitors = competition['competitors'] as List<dynamic>? ?? const [];
    String home = '', away = '';
    for (final item in competitors) {
      if (item is! Map) continue;
      final c = Map<String, dynamic>.from(item);
      final team = c['team'] is Map ? Map<String, dynamic>.from(c['team'] as Map) : <String, dynamic>{};
      final name = pick(team, ['displayName', 'name', 'shortDisplayName']);
      if (c['homeAway'] == 'home') home = name;
      if (c['homeAway'] == 'away') away = name;
    }
    if (home.isEmpty) home = pick(event, ['homeTeam', 'home_team', 'home_team_name', 'team1', 'localTeamName']);
    if (away.isEmpty) away = pick(event, ['awayTeam', 'away_team', 'away_team_name', 'team2', 'visitorTeamName']);
    if (home.isEmpty && event['teams'] is Map) {
      final teams = Map<String, dynamic>.from(event['teams'] as Map);
      home = pick(teams['home'] is Map ? Map<String, dynamic>.from(teams['home']) : {}, ['name', 'displayName']);
      away = pick(teams['away'] is Map ? Map<String, dynamic>.from(teams['away']) : {}, ['name', 'displayName']);
    }
    if (home.isEmpty || away.isEmpty) {
      final name = pick(event, ['name', 'shortName']);
      final split = name.split(' at ');
      if (split.length == 2) { away = away.isEmpty ? split.first.trim() : away; home = home.isEmpty ? split.last.trim() : home; }
      else {
        final versus = name.split(' vs. ');
        if (versus.length == 2) { home = home.isEmpty ? versus.first.trim() : home; away = away.isEmpty ? versus.last.trim() : away; }
      }
    }
    final dateText = pick(event, ['date', 'utcDate', 'kickoff', 'kickoff_time', 'datetime', 'startTime']);
    DateTime? date = DateTime.tryParse(dateText);
    if (date == null && event['datetime'] is num) date = DateTime.fromMillisecondsSinceEpoch((event['datetime'] as num).toInt() * 1000, isUtc: true);
    if (date == null || home.isEmpty || away.isEmpty) throw const FormatException('Fixture data is incomplete');
    final statusMap = event['status'] is Map ? Map<String, dynamic>.from(event['status'] as Map) : <String, dynamic>{};
    final type = statusMap['type'] is Map ? Map<String, dynamic>.from(statusMap['type'] as Map) : <String, dynamic>{};
    final status = pick(type, ['shortDetail', 'detail', 'name']).isNotEmpty
        ? pick(type, ['shortDetail', 'detail', 'name']) : pick(statusMap, ['short', 'long', 'status']).isNotEmpty ? pick(statusMap, ['short', 'long', 'status']) : 'Scheduled';
    final leagueName = pick(event, ['competition', 'league', 'leagueName']);
    return Fixture(
      id: pick(event, ['id', 'match_id', 'fixture_id']).isNotEmpty ? pick(event, ['id', 'match_id', 'fixture_id']) : '${date.toIso8601String()}-$home-$away',
      home: home, away: away, competition: leagueName.isNotEmpty ? leagueName : league,
      kickoff: date.toLocal(), status: status, source: source, leagueId: league,
    );
  }

}

class FixtureSourceException implements Exception {
  final String message;
  const FixtureSourceException(this.message);
  @override
  String toString() => message;
}

class FixtureService {
  static const leagues = <String>[
    'eng.1', 'eng.2', 'esp.1', 'ger.1', 'ita.1', 'fra.1', 'ned.1',
    'por.1', 'sco.1', 'usa.1', 'mex.1', 'bra.1', 'arg.1',
    'bel.1', 'tur.1', 'swe.1', 'nor.1', 'den.1', 'aus.1', 'jpn.1',
    'sau.1', 'uefa.champions', 'uefa.europa', 'uefa.europa.conf',
    'conmebol.libertadores', 'conmebol.sudamericana', 'caf.champions',
  ];

  Future<List<Fixture>> search(DateTime start, DateTime end) async {
    final client = http.Client();
    try {
      final unique = <String, Fixture>{};
      final failures = <String, int>{};
      var successfulResponses = 0;
      final days = <DateTime>[];
      for (var day = DateTime(start.year, start.month, start.day);
          !day.isAfter(DateTime(end.year, end.month, end.day));
          day = day.add(const Duration(days: 1))) { days.add(day); }

      final jobs = <Future<void> Function()>[];
      for (final league in leagues) {
        for (final day in days) {
          jobs.add(() async {
            final date = _dateCode(day);
            final endpoints = <({Uri uri, String source})>[
              (uri: Uri.https('site.api.espn.com', '/apis/site/v2/sports/soccer/$league/scoreboard', {'dates': date, 'limit': '100'}), source: 'ESPN'),
              (uri: Uri.https('site.web.api.espn.com', '/apis/site/v2/sports/soccer/$league/scoreboard', {'dates': date, 'limit': '100'}), source: 'ESPN backup'),
              (uri: Uri.https('worldcup26.ir', '/get/soccer/$league/scoreboard', {'dates': date}), source: 'Football data backup'),
            ];
            for (final endpoint in endpoints) {
              var succeeded = false;
              for (var attempt = 0; attempt < 2; attempt++) {
                try {
                  final response = await client.get(endpoint.uri, headers: const {
                    'Accept': 'application/json',
                    'User-Agent': 'GoalEdgeVIP/1.2 (Android; fixture schedule client)',
                  }).timeout(const Duration(seconds: 12));
                  if (response.statusCode == 429 || response.statusCode >= 500) {
                    failures['${response.statusCode}'] = (failures['${response.statusCode}'] ?? 0) + 1;
                    if (attempt == 0) {
                      final seconds = int.tryParse(response.headers['retry-after'] ?? '') ?? 2;
                      await Future.delayed(Duration(seconds: seconds.clamp(1, 5).toInt()));
                      continue;
                    }
                    break;
                  }
                  if (response.statusCode != 200) {
                    failures['${endpoint.source} HTTP ${response.statusCode}'] = (failures['${endpoint.source} HTTP ${response.statusCode}'] ?? 0) + 1;
                    break;
                  }
                  final decoded = jsonDecode(utf8.decode(response.bodyBytes));
                  if (decoded is! Map) { failures['invalid JSON shape'] = (failures['invalid JSON shape'] ?? 0) + 1; break; }
                  successfulResponses++;
                  dynamic events = decoded['events'] ?? decoded['matches'] ?? decoded['fixtures'] ?? decoded['response'] ?? decoded['results'] ?? decoded['data'];
                  if (events is Map) events = events['events'] ?? events['matches'] ?? events['fixtures'] ?? events['results'] ?? events['data'];
                  var parsedFixtures = 0;
                  if (events is List) {
                    for (final event in events) {
                      if (event is! Map) continue;
                      try {
                        final fixture = Fixture.fromJson(Map<String, dynamic>.from(event), _leagueName(league), source: endpoint.source);
                        unique['${fixture.id}-${fixture.kickoff.toUtc().millisecondsSinceEpoch}'] = fixture;
                        parsedFixtures++;
                      } on FormatException { /* Ignore malformed rows, keep valid fixtures. */ }
                    }
                  }
                  // An empty or unrecognised primary response is not a usable
                  // fixture result: try the next provider before giving up.
                  if (parsedFixtures > 0) { succeeded = true; break; }
                } on TimeoutException {
                  failures['timeout'] = (failures['timeout'] ?? 0) + 1;
                  if (attempt == 0) { await Future.delayed(const Duration(milliseconds: 700)); continue; }
                } catch (_) {
                  failures['network/DNS/TLS'] = (failures['network/DNS/TLS'] ?? 0) + 1;
                  break;
                }
              }
              if (succeeded) break;
            }
          });
        }
      }
      // Four requests at a time avoids socket exhaustion and provider throttling.
      for (var offset = 0; offset < jobs.length; offset += 4) {
        await Future.wait(jobs.skip(offset).take(4).map((job) => job()));
      }
      if (successfulResponses == 0) {
        final detail = failures.entries.map((e) => '${e.key}: ${e.value}').join(', ');
        throw FixtureSourceException('All fixture providers failed. ${detail.isEmpty ? 'No response received.' : detail}. Verify mobile data/Wi-Fi and retry.');
      }
      final fixtures = unique.values.toList()..sort((a, b) => a.kickoff.compareTo(b.kickoff));
      return fixtures;
    } finally { client.close(); }
  }

  static String _dateCode(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';

  static String _leagueName(String id) {
    const names = {
      'eng.1': 'Premier League', 'eng.2': 'English Championship',
      'esp.1': 'La Liga', 'ger.1': 'Bundesliga', 'ita.1': 'Serie A',
      'fra.1': 'Ligue 1', 'ned.1': 'Eredivisie', 'por.1': 'Primeira Liga',
      'sco.1': 'Scottish Premiership', 'usa.1': 'MLS', 'mex.1': 'Liga MX',
      'bra.1': 'Brazilian Serie A', 'arg.1': 'Argentine Primera',
      'uefa.champions': 'UEFA Champions League',
      'uefa.europa': 'UEFA Europa League',
      'uefa.europa.conf': 'UEFA Conference League',
    };
    return names[id] ?? id;
  }
}


class TeamForm {
  final int played;
  final double goalsFor;
  final double goalsAgainst;
  const TeamForm(this.played, this.goalsFor, this.goalsAgainst);
}

class MatchFormService {
  Future<Map<String, TeamForm>> load(String leagueId, DateTime before) async {
    final client = http.Client();
    final totals = <String, List<double>>{};
    try {
      // Pull recent completed scoreboards for this competition only.
      final dates = List<DateTime>.generate(28, (i) => DateTime(before.year, before.month, before.day).subtract(Duration(days: i + 1)));
      for (var offset = 0; offset < dates.length; offset += 7) {
        final batch = dates.skip(offset).take(7);
        await Future.wait(batch.map((day) async {
          final code = '${day.year.toString().padLeft(4, '0')}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
          final uri = Uri.https('site.api.espn.com', '/apis/site/v2/sports/soccer/$leagueId/scoreboard', {'dates': code, 'limit': '100'});
          try {
            final response = await client.get(uri, headers: const {'Accept':'application/json','User-Agent':'GoalEdgeVIP/2.0'}).timeout(const Duration(seconds: 9));
            if (response.statusCode != 200) return;
            final body = jsonDecode(utf8.decode(response.bodyBytes));
            if (body is! Map || body['events'] is! List) return;
            for (final event in body['events']) {
              if (event is! Map) continue;
              final comps = event['competitions'];
              if (comps is! List || comps.isEmpty || comps.first is! Map) continue;
              final competitors = (comps.first as Map)['competitors'];
              if (competitors is! List || competitors.length < 2) continue;
              for (final c in competitors) {
                if (c is! Map || c['team'] is! Map) continue;
                final team = c['team'] as Map;
                final name = (team['displayName'] ?? team['name'] ?? '').toString().trim();
                final score = double.tryParse((c['score'] ?? '').toString());
                if (name.isEmpty || score == null) continue;
                final other = competitors.firstWhere((x) => x is Map && x['homeAway'] != c['homeAway'], orElse: () => null);
                if (other is! Map) continue;
                final conceded = double.tryParse((other['score'] ?? '').toString());
                if (conceded == null) continue;
                final row = totals.putIfAbsent(name.toLowerCase(), () => [0,0,0]);
                row[0] += 1.0; row[1] += score; row[2] += conceded;
              }
            }
          } catch (_) { /* Missing historical days are excluded, never fabricated. */ }
        }));
      }
      return {for (final e in totals.entries) e.key: TeamForm(e.value[0].toInt(), e.value[1], e.value[2])};
    } finally { client.close(); }
  }
}

class AnalyzerPage extends StatefulWidget {
  const AnalyzerPage({super.key});
  @override
  State<AnalyzerPage> createState() => _AnalyzerPageState();
}

class _AnalyzerPageState extends State<AnalyzerPage> {
  final home = TextEditingController();
  final away = TextEditingController();
  final competition = TextEditingController();
  final lambdaHome = TextEditingController();
  final lambdaAway = TextEditingController();
  final odds = TextEditingController();
  final fixtureSearch = TextEditingController();
  final fixtureService = FixtureService();
  final formService = MatchFormService();
  String? selectedLeagueId;
  bool analysing = false;
  DateTime selectedDate = DateTime.now();
  List<Fixture> fixtures = [];
  bool loadingFixtures = false;
  String? fixtureError;
  String? selectedKickoff;
  String? error;
  Analysis? result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => loadFixtures());
  }

  @override
  void dispose() {
    for (final controller in [home, away, competition, lambdaHome, lambdaAway, odds, fixtureSearch]) {
      controller.dispose();
    }
    super.dispose();
  }

  double poisson(int goals, double lambda) =>
      (exp(-lambda) * pow(lambda, goals) / _factorial(goals)).toDouble();

  int _factorial(int n) {
    var value = 1;
    for (var i = 2; i <= n; i++) { value *= i; }
    return value;
  }

  Future<void> chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'SELECT FIXTURE DATE',
    );
    if (picked == null || !mounted) return;
    setState(() => selectedDate = picked);
    await loadFixtures();
  }

  Future<void> loadFixtures() async {
    setState(() {
      loadingFixtures = true;
      fixtureError = null;
      fixtures = [];
    });
    try {
      final found = await fixtureService.search(
        selectedDate,
        selectedDate,
      );
      if (!mounted) return;
      setState(() {
        fixtures = found;
        loadingFixtures = false;
        if (found.isEmpty) {
          fixtureError = 'No fixtures were returned for this date range. Try another date or enter the teams manually.';
        }
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        loadingFixtures = false;
        fixtureError = 'The fixture search timed out. Check your internet connection and tap refresh.';
      });
    } on FixtureSourceException catch (e) {
      if (!mounted) return;
      setState(() {
        loadingFixtures = false;
        fixtureError = '${e.message} You can still enter the teams manually.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loadingFixtures = false;
        fixtureError = 'Fixture search failed: ${e.runtimeType}. Check your internet connection and retry, or enter the teams manually.';
      });
    }
  }

  List<Fixture> get visibleFixtures {
    final query = fixtureSearch.text.trim().toLowerCase();
    if (query.isEmpty) return fixtures;
    return fixtures.where((fixture) =>
      '${fixture.home} ${fixture.away} ${fixture.competition}'.toLowerCase().contains(query)
    ).toList();
  }

  void selectFixture(Fixture fixture) {
    setState(() {
      home.text = fixture.home;
      away.text = fixture.away;
      competition.text = fixture.competition;
      selectedKickoff = '${_dateLabel(fixture.kickoff)} · ${_timeLabel(fixture.kickoff)} (${fixture.status})';
      result = null;
      error = null;
      selectedLeagueId = fixture.leagueId;
      // Do not carry an old match's manually-entered expected-goal values forward.
      lambdaHome.clear();
      lambdaAway.clear();
    });
    FocusScope.of(context).unfocus();
  }

  String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  String _timeLabel(DateTime date) => '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  Future<void> analyse() async {
    final priceText = odds.text.trim();
    final price = priceText.isEmpty ? null : double.tryParse(priceText);
    if (home.text.trim().isEmpty || away.text.trim().isEmpty) {
      setState(() { error = 'Choose a fixture or enter both team names.'; result = null; }); return;
    }
    if (priceText.isNotEmpty && (price == null || price <= 1)) {
      setState(() { error = 'Odds must be a decimal price greater than 1.00.'; result = null; }); return;
    }
    setState(() { analysing = true; error = null; result = null; });
    double? h = double.tryParse(lambdaHome.text.trim());
    double? a = double.tryParse(lambdaAway.text.trim());
    var evidence = 'User-entered expected-goals estimates';
    var homePlayed = 0, awayPlayed = 0;
    if (selectedLeagueId != null) {
      try {
        final formDate = selectedDate.isAfter(DateTime.now()) ? DateTime.now() : selectedDate;
        final forms = await formService.load(selectedLeagueId!, formDate);
        TeamForm? find(String name) {
          final key = name.trim().toLowerCase();
          if (forms.containsKey(key)) return forms[key];
          for (final entry in forms.entries) {
            if (entry.key == key || entry.key.contains(key) || key.contains(entry.key)) return entry.value;
          }
          return null;
        }
        final hf = find(home.text), af = find(away.text);
        if (hf != null && af != null && hf.played >= 2 && af.played >= 2) {
          // Competition-specific rates; blend attack with opponent defensive record.
          final allFor = forms.values.fold<double>(0, (v, f) => v + f.goalsFor);
          final allPlayed = forms.values.fold<int>(0, (v, f) => v + f.played);
          final leagueRate = allPlayed > 0 ? (allFor / allPlayed).clamp(0.65, 2.2) : 1.35;
          final hAttack = (hf.goalsFor / hf.played);
          final aDefence = (af.goalsAgainst / af.played);
          final aAttack = (af.goalsFor / af.played);
          final hDefence = (hf.goalsAgainst / hf.played);
          h = ((hAttack / leagueRate) * (aDefence / leagueRate) * leagueRate * 1.08).clamp(0.15, 4.5).toDouble();
          a = ((aAttack / leagueRate) * (hDefence / leagueRate) * leagueRate * 0.92).clamp(0.15, 4.5).toDouble();
          homePlayed = hf.played; awayPlayed = af.played;
          evidence = 'ESPN recent results: $homePlayed home-team records and $awayPlayed away-team records (28-day window)';
        }
      } catch (_) { /* Fall back only when user supplied estimates exist. */ }
    }
    // Manual matches require explicit estimates; never silently reuse fixed defaults.
    if (h == null || a == null) {
      if (mounted) setState(() { analysing = false; error = 'Recent team scores were unavailable. Enter expected goals for both teams manually; the app will not invent them.'; });
      return;
    }
    if (h < 0 || a < 0 || h > 6 || a > 6) {
      if (mounted) setState(() { analysing = false; error = 'Enter valid expected goals between 0 and 6.'; }); return;
    }
    final total = h + a;
    final over = (1 - exp(-total) * (1 + total + total * total / 2)).toDouble();
    final implied = price == null ? null : (1 / price).toDouble();
    final ev = price == null ? null : (over * price - 1).toDouble();
    var bestScore = '0–0'; var bestProb = -1.0;
    for (var x = 0; x <= 8; x++) { for (var y = 0; y <= 8; y++) {
      final probability = poisson(x, h) * poisson(y, a);
      if (probability > bestProb) { bestProb = probability; bestScore = '$x–$y'; }
    }}
    final verdict = over >= 0.60 && (price == null || (ev != null && ev > 0.03)) ? 'PICK OVER 2.5' : 'AVOID';
    final reasons = <String>[
      'Estimated goals: ${home.text.trim()} ${h.toStringAsFixed(2)}; ${away.text.trim()} ${a.toStringAsFixed(2)} (total ${total.toStringAsFixed(2)}).',
      'Poisson Over 2.5 probability: ${(over * 100).toStringAsFixed(1)}%.',
      evidence,
      if (price != null) 'Odds ${price.toStringAsFixed(2)} imply ${(implied! * 100).toStringAsFixed(1)}%; model expected return ${(ev! * 100).toStringAsFixed(1)}%.',
      if (price == null) 'No odds supplied: betting value versus market price cannot be assessed.',
      'This is a statistical model, not an AI-generated certainty. Recent score data does not include verified xG, injuries or confirmed lineups.',
    ];
    if (!mounted) return;
    setState(() {
      analysing = false; error = null;
      lambdaHome.text = h!.toStringAsFixed(2); lambdaAway.text = a!.toStringAsFixed(2);
      result = Analysis(fixture: '${home.text.trim()} vs ${away.text.trim()}', competition: competition.text.trim(), kickoff: selectedKickoff,
        over: over, score: bestScore, odds: price, implied: implied, ev: ev, verdict: verdict, reasons: reasons);
    });
  }

  Widget field(String label, TextEditingController controller,
      {String? hint, TextInputType type = TextInputType.text}) =>
      TextField(controller: controller, keyboardType: type,
        decoration: InputDecoration(labelText: label, hintText: hint));

  @override
  Widget build(BuildContext context) {
    final shown = visibleFixtures;
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.sports_soccer, color: Color(0xFF37D995)),
          SizedBox(width: 10),
          Text('GOALEDGE VIP', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        ]),
        actions: [IconButton(
          tooltip: 'About',
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'GoalEdge VIP',
            applicationVersion: '1.0.0',
            children: const [
              Text('Search football fixtures by date using ESPN and secondary football-data sources, then calculate Over 2.5 probability using your expected-goals inputs. Coverage varies by competition and provider.'),
              SizedBox(height: 12),
              Text('Developed by Austin Max', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          icon: const Icon(Icons.info_outline),
        )],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF123C34), Color(0xFF17263B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('OVER 2.5 GOALS ANALYSER', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text('Find upcoming fixtures by date, select a match and analyse its goal probability with an independent Poisson model.', style: TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 18),
          const SectionTitle('MATCH DETAILS'),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: chooseDate,
              icon: const Icon(Icons.calendar_month),
              label: Text('FROM ${_dateLabel(selectedDate)}'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            )),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Refresh fixtures',
              onPressed: loadingFixtures ? null : loadFixtures,
              icon: const Icon(Icons.refresh),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 5, bottom: 10),
            child: Text('Searches the selected calendar date across supported competitions. Search by team or competition below, then tap a fixture to fill match details.', style: TextStyle(color: Colors.white60, fontSize: 12)),
          ),
          TextField(controller: fixtureSearch, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Search teams or competition', hintText: 'e.g. Arsenal, Barcelona, Champions League')),
          const SizedBox(height: 10),
          if (loadingFixtures)
            const Padding(
              padding: EdgeInsets.all(22),
              child: Center(child: Column(children: [CircularProgressIndicator(), SizedBox(height: 10), Text('Loading upcoming fixtures…', style: TextStyle(color: Colors.white70))])),
            )
          else if (fixtureError != null)
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: const Color(0xFF1B293D), borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, color: Colors.orangeAccent),
                const SizedBox(width: 9),
                Expanded(child: Text(fixtureError!, style: const TextStyle(color: Colors.white70))),
              ]),
            )
          else if (shown.isEmpty)
            const Padding(padding: EdgeInsets.all(12), child: Text('No matches match your search. Try another team name.', style: TextStyle(color: Colors.white60)))
          else
            Container(
              constraints: const BoxConstraints(maxHeight: 300),
              decoration: BoxDecoration(color: const Color(0xFF111D2D), borderRadius: BorderRadius.circular(14)),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: shown.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 12, endIndent: 12),
                itemBuilder: (context, index) {
                  final fixture = shown[index];
                  return ListTile(
                    dense: true,
                    onTap: () => selectFixture(fixture),
                    title: Text('${fixture.home} vs ${fixture.away}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${fixture.competition} · ${_dateLabel(fixture.kickoff)} ${_timeLabel(fixture.kickoff)} · ${fixture.source}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    trailing: const Icon(Icons.add_circle_outline, color: Color(0xFF37D995)),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          field('Home team', home),
          const SizedBox(height: 10),
          field('Away team', away),
          const SizedBox(height: 10),
          field('Competition', competition),
          if (selectedKickoff != null) ...[
            const SizedBox(height: 8),
            Row(children: [const Icon(Icons.schedule, size: 16, color: Color(0xFF37D995)), const SizedBox(width: 7), Expanded(child: Text('Kick-off: $selectedKickoff', style: const TextStyle(color: Colors.white70, fontSize: 12))) ]),
          ],
          const SizedBox(height: 20),
          const SectionTitle('EXPECTED GOALS INPUT'),
          const SizedBox(height: 6),
          const Text('For a selected ESPN fixture, the app attempts to estimate expected goals from the teams’ recent competition scores. If recent data is unavailable, enter both values manually. Values are cleared when you select another fixture.', style: TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: field('Home expected goals λ (0–6)', lambdaHome, type: const TextInputType.numberWithOptions(decimal: true))),
            const SizedBox(width: 10),
            Expanded(child: field('Away expected goals λ (0–6)', lambdaAway, type: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          const SizedBox(height: 10),
          field('Over 2.5 decimal odds (optional)', odds, hint: 'e.g. 1.85', type: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: analysing ? null : analyse,
            icon: const Icon(Icons.analytics_outlined),
            label: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(analysing ? 'LOADING MATCH FORM…' : 'ANALYSE MATCH', style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          if (result != null) ...[
            const SizedBox(height: 22),
            ResultCard(result: result!),
          ],
          const SizedBox(height: 18),
          const Text('FIXTURE DATA: Schedules are retrieved from ESPN and secondary sources. ANALYSIS: Selected fixtures use recent ESPN competition scores where available to estimate team attack and defence rates, then calculate match-specific Poisson probabilities. Missing data requires manual expected-goals inputs. Injuries, xG and confirmed lineups are not included. No prediction is guaranteed.', style: TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }
}

class Analysis {
  final String fixture, competition, score, verdict;
  final String? kickoff;
  final double over;
  final double? odds, implied, ev;
  final List<String> reasons;
  Analysis({required this.fixture, required this.competition, required this.kickoff, required this.over, required this.score, required this.odds, required this.implied, required this.ev, required this.verdict, required this.reasons});
}

class ResultCard extends StatelessWidget {
  final Analysis result;
  const ResultCard({super.key, required this.result});
  @override
  Widget build(BuildContext context) {
    final good = result.verdict == 'PICK OVER 2.5';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ANALYSIS RESULT', style: TextStyle(color: Color(0xFF37D995), fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 8),
          Text(result.fixture, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (result.competition.isNotEmpty) Text(result.competition, style: const TextStyle(color: Colors.white60)),
          if (result.kickoff != null) Text('Kick-off: ${result.kickoff}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const Divider(height: 24),
          _line('PREDICTION', result.verdict, valueColor: good ? const Color(0xFF37D995) : Colors.orangeAccent),
          _line('OVER 2.5 PROBABILITY', '${(result.over * 100).toStringAsFixed(1)}%'),
          _line('MOST LIKELY SCORE', result.score),
          _line('ODDS', result.odds?.toStringAsFixed(2) ?? 'Unavailable'),
          if (result.implied != null) _line('IMPLIED PROBABILITY', '${(result.implied! * 100).toStringAsFixed(1)}%'),
          if (result.ev != null) _line('EXPECTED RETURN', '${(result.ev! * 100).toStringAsFixed(1)}%'),
          const Divider(height: 24),
          const Text('ANALYSIS', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...result.reasons.map((reason) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text('• $reason', style: const TextStyle(color: Colors.white70)))),
          const SizedBox(height: 8),
          Text('FINAL ADVICE: ${result.verdict}', style: TextStyle(fontWeight: FontWeight.w900, color: good ? const Color(0xFF37D995) : Colors.orangeAccent)),
        ]),
      ),
    );
  }

  Widget _line(String label, String value, {Color? valueColor}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          Flexible(child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.bold, color: valueColor))),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: Color(0xFF37D995)));
}
