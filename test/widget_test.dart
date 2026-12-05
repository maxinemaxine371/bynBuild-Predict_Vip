import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goal_edge_vip/main.dart';

void main() {
  testWidgets('GoalEdge VIP app starts with the expected title',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GoalEdgeApp());

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'GoalEdge VIP');
  });
}
