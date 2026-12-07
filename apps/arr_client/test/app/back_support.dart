library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<bool> recordBackHandling(WidgetTester tester) {
  final told = <bool>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        told.add(call.arguments as bool);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  return told;
}

typedef Cover = ({String name, bool sheet, bool root});

const covers = <Cover>[
  (name: 'a sheet', sheet: true, root: false),
  (name: 'a sheet of the root navigator', sheet: true, root: true),
  (name: 'a page', sheet: false, root: false),
  (name: 'a page of the root navigator', sheet: false, root: true),
];

Future<void> coverAndClose(
  WidgetTester tester,
  Finder anchor,
  Cover cover,
) async {
  final context = tester.element(anchor.first);
  final navigator = Navigator.of(context, rootNavigator: cover.root);
  final Future<void> shown = cover.sheet
      ? showModalBottomSheet<void>(
          context: context,
          useRootNavigator: cover.root,
          builder: (_) => const Text('Covering'),
        )
      : navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Covering')),
          ),
        );
  await tester.pumpAndSettle();
  expect(find.text('Covering'), findsOneWidget);
  navigator.pop();
  await tester.pumpAndSettle();
  await shown;
  expect(find.text('Covering'), findsNothing);
}
