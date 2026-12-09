import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../readarr_routes.dart';
import 'author_detail.dart';
import 'book_detail.dart';
import 'readarr_sources.dart';

List<ModuleScreen> readarrScreens(
  ReadarrSources Function(InstanceContext instance) sourcesOf,
  Widget Function(InstanceContext instance) unmapped,
) {
  ModuleScreen screen(
    String path,
    Widget? Function(ReadarrSources sources, int? Function(String name) number)
    build,
  ) => ModuleScreen(
    path: path,
    builder: (context, instance, parameters) =>
        build(
          sourcesOf(instance),
          (name) => int.tryParse(parameters[name] ?? ''),
        ) ??
        Scaffold(appBar: AppBar(), body: ItemGoneView()),
  );

  return [
    ModuleScreen(
      path: unmappedPath,
      builder: (context, instance, parameters) => unmapped(instance),
    ),
    screen(
      authorPath,
      (sources, number) => switch (number('authorId')) {
        final id? => AuthorScreen(sources: sources, authorId: id),
        null => null,
      },
    ),
    screen(
      bookPath,
      (sources, number) => switch (number('bookId')) {
        final id? => BookScreen(sources: sources, bookId: id),
        null => null,
      },
    ),
  ];
}
