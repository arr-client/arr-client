library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/empty_state_checks.dart'
    as shared
    show buttonLabelled, expectButtonAtLeast48;

import '../../app/fake_library.dart';
import '../../app/support.dart';

class Importer implements ExistingImport {
  Importer(this.kinds);

  final Set<MediaKind> kinds;

  @override
  Set<MediaKind> get itemKinds => kinds;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ListedMovies implements ImportListMovies {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Shelved extends FakeLibrary implements LibraryShelves {
  Shelved(this.shelf, {super.itemKind});

  @override
  final LibraryProvider shelf;
}

class ImportingModule extends FakeModule {
  ImportingModule(
    super.id, {
    required super.offers,
    super.itemKind,
    super.category,
    super.library,
    this.importKinds,
    this.importLists = false,
  });

  final Set<MediaKind>? importKinds;

  final bool importLists;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    if (T == LookupProvider && importLists) return ListedMovies() as T;
    if (T == LookupProvider && importKinds != null) {
      return Importer(importKinds!) as T;
    }
    return super.capability<T>(context);
  }
}

FakeModule seerrModule() => FakeModule(
  'seerr',
  offers: {CapabilityKind.discovery},
  category: ModuleCategory.requests,
);

String locationOf(WidgetTester tester) {
  final router =
      tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
          as GoRouter;
  return router.routerDelegate.currentConfiguration.last.matchedLocation;
}

Finder buttonLabelled(String label) => shared.buttonLabelled(label);

void expectButtonAtLeast48(WidgetTester tester, String label) {
  shared.expectButtonAtLeast48(tester, label);
  final drawn = tester.getSize(
    find
        .descendant(of: buttonLabelled(label), matching: find.byType(Material))
        .first,
  );
  expect(
    drawn.height,
    greaterThanOrEqualTo(48),
    reason: '$label is drawn short',
  );
  expect(
    drawn.width,
    greaterThanOrEqualTo(48),
    reason: '$label is drawn narrow',
  );
}

void expectButtonsBelowWords(
  WidgetTester tester,
  String words,
  List<String> labels,
) {
  final line = tester.getTopLeft(find.text(words)).dy;
  for (final label in labels) {
    expect(
      tester.getTopLeft(buttonLabelled(label)).dy,
      greaterThan(line),
      reason: '$label is not below the words',
    );
  }
}

void expectButtonsAboveWords(
  WidgetTester tester,
  String words,
  List<String> labels,
) {
  final line = tester.getTopLeft(find.text(words)).dy;
  for (final label in labels) {
    expect(
      tester.getTopLeft(buttonLabelled(label)).dy,
      lessThan(line),
      reason: '$label is not above the words',
    );
  }
}

void expectInOrder(WidgetTester tester, List<Finder> finders) {
  final tops = [for (final finder in finders) tester.getTopLeft(finder).dy];
  expect(tops, [...tops]..sort(), reason: 'not in reading order');
  expect(tops.toSet().length, tops.length);
}
