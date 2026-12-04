import 'dart:math';
import 'package:flutter/material.dart';

void main() => runApp(const GoalEdgeApp());

class GoalEdgeApp extends StatelessWidget {
  const GoalEdgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoalEdge VIP',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16A36A), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0B1220),
        cardTheme: const CardThemeData(color: Color(0xFF151F30), elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: const Color(0xFF1B293D),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          labelStyle: const TextStyle(color: Colors.white70),
        ),
      ),
      home: const AnalyzerPage(),
    );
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
  final lambdaHome = TextEditingController(text: '1.45');
  final lambdaAway = TextEditingController(text: '1.20');
  final odds = TextEditingController();
  String? error;
  Analysis? result;

  @override
  void dispose() {
    for (final c in [home, away, competition, lambdaHome, lambdaAway, odds]) {
      c.dispose();
    }
    super.dispose();
  }

  double poisson(int goals, double lambda) =>
      exp(-lambda) * pow(lambda, goals) / _factorial(goals);

  int _factorial(int n) {
    var v = 1;
    for (var i = 2; i <= n; i++) { v *= i; }
    return v;
  }

  void analyse() {
    final h = double.tryParse(lambdaHome.text.trim());
    final a = double.tryParse(lambdaAway.text.trim());
    final priceText = odds.text.trim();
    final price = priceText.isEmpty ? null : double.tryParse(priceText);
    if (home.text.trim().isEmpty || away.text.trim().isEmpty) {
      setState(() { error = 'Enter both team names.'; result = null; }); return;
    }
    if (h == null || a == null || h < 0 || a < 0 || h > 6 || a > 6) {
      setState(() { error = 'Enter valid expected goals between 0 and 6.'; result = null; }); return;
    }
    if (priceText.isNotEmpty && (price == null || price <= 1)) {
      setState(() { error = 'Odds must be a decimal price greater than 1.00.'; result = null; }); return;
    }
    final total = h + a;
    final over = 1 - exp(-total) * (1 + total + total * total / 2);
    final implied = price == null ? null : 1 / price;
    final ev = price == null ? null : over * price - 1;

    var bestScore = '0–0';
    var bestProb = -1.0;
    for (var x = 0; x <= 8; x++) {
      for (var y = 0; y <= 8; y++) {
        final p = poisson(x, h) * poisson(y, a);
        if (p > bestProb) { bestProb = p; bestScore = '$x–$y'; }
      }
    }
    final value = ev != null && ev > 0.03;
    final pick = over >= 0.60 && (price == null || value);
    final verdict = pick ? 'PICK OVER 2.5' : 'AVOID';
    final reasons = <String>[
      'Model total: ${total.toStringAsFixed(2)} expected goals; Poisson Over 2.5 probability ${(over * 100).toStringAsFixed(1)}%.',
      if (price != null) 'Odds ${price.toStringAsFixed(2)} imply ${(implied! * 100).toStringAsFixed(1)}% before margin; estimated expected return ${(ev! * 100).toStringAsFixed(1)}%.',
      if (price == null) 'Odds were not supplied, so betting value cannot be assessed.',
      'Main limitation: this result depends on the entered expected-goals estimates; it does not verify live form, xG, lineups, injuries or market movement.',
    ];
    setState(() {
      error = null;
      result = Analysis(
        fixture: '${home.text.trim()} vs ${away.text.trim()}',
        competition: competition.text.trim(),
        over: over, score: bestScore, odds: price, implied: implied, ev: ev,
        verdict: verdict, reasons: reasons,
      );
    });
  }

  Widget field(String label, TextEditingController controller, {String? hint, TextInputType type = TextInputType.text}) =>
      TextField(controller: controller, keyboardType: type, decoration: InputDecoration(labelText: label, hintText: hint));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [Icon(Icons.sports_soccer, color: Color(0xFF37D995)), SizedBox(width: 10), Text('GOALEDGE VIP', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2))]),
        actions: [IconButton(tooltip: 'About', onPressed: () => showAboutDialog(context: context, applicationName: 'GoalEdge VIP', applicationVersion: '1.0.0', children: const [Text('A transparent Poisson Over 2.5 probability calculator. It does not fetch live football data or guarantee outcomes.')]), icon: const Icon(Icons.info_outline))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF123C34), Color(0xFF17263B)]), borderRadius: BorderRadius.circular(18)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('OVER 2.5 GOALS ANALYSER', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text('Estimate goal probability with an independent Poisson model. Use evidence-based expected goals, not guesses.', style: TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 18),
          const SectionTitle('MATCH DETAILS'),
          const SizedBox(height: 10),
          field('Home team', home),
          const SizedBox(height: 10),
          field('Away team', away),
          const SizedBox(height: 10),
          field('Competition (optional)', competition),
          const SizedBox(height: 20),
          const SectionTitle('EXPECTED GOALS INPUT'),
          const SizedBox(height: 6),
          const Text('Enter your estimated goals for each team after considering form, home/away data, xG, tactics and team news.', style: TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: field('Home λ (0–6)', lambdaHome, type: const TextInputType.numberWithOptions(decimal: true))),
            const SizedBox(width: 10),
            Expanded(child: field('Away λ (0–6)', lambdaAway, type: const TextInputType.numberWithOptions(decimal: true))),
          ]),
          const SizedBox(height: 10),
          field('Over 2.5 decimal odds (optional)', odds, hint: 'e.g. 1.85', type: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: analyse,
            icon: const Icon(Icons.analytics_outlined),
            label: const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('ANALYSE MATCH', style: TextStyle(fontWeight: FontWeight.bold))),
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
          const Text('IMPORTANT: This app calculates probabilities from the values you enter. It does not currently retrieve verified live fixtures, team statistics, xG, injuries, lineups or bookmaker odds. No prediction is guaranteed.', style: TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }
}

class Analysis {
  final String fixture, competition, score, verdict;
  final double over;
  final double? odds, implied, ev;
  final List<String> reasons;
  Analysis({required this.fixture, required this.competition, required this.over, required this.score, required this.odds, required this.implied, required this.ev, required this.verdict, required this.reasons});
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
          const Divider(height: 24),
          _line('PREDICTION', result.verdict, valueColor: good ? const Color(0xFF37D995) : Colors.orangeAccent),
          _line('CONFIDENCE LEVEL', '${(result.over * 100).toStringAsFixed(1)}%'),
          _line('CORRECT SCORE', result.score),
          _line('ODDS', result.odds?.toStringAsFixed(2) ?? 'Unavailable'),
          if (result.implied != null) _line('IMPLIED PROBABILITY', '${(result.implied! * 100).toStringAsFixed(1)}%'),
          if (result.ev != null) _line('EXPECTED RETURN', '${(result.ev! * 100).toStringAsFixed(1)}%'),
          const Divider(height: 24),
          const Text('ANALYSIS', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...result.reasons.map((r) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text('• $r', style: const TextStyle(color: Colors.white70)))),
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
