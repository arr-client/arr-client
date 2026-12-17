import 'package:flutter/widgets.dart';

abstract interface class TorrentLibrary {
  bool get configured;

  bool get complete;

  bool get failed;

  bool? inQueue(Iterable<String> hashes);

  Widget? line(BuildContext context, Iterable<String> hashes);
}

final class NoTorrentLibrary implements TorrentLibrary {
  const NoTorrentLibrary();

  @override
  bool get configured => false;

  @override
  bool get complete => false;

  @override
  bool get failed => false;

  @override
  bool? inQueue(Iterable<String> hashes) => null;

  @override
  Widget? line(BuildContext context, Iterable<String> hashes) => null;
}

typedef TorrentLibraryBuilder = Widget Function(
  BuildContext context,
  TorrentLibrary library,
);

class TorrentLibraryScope extends InheritedWidget {
  const TorrentLibraryScope({
    required this.host,
    required super.child,
    super.key,
  });

  final Widget Function(BuildContext context, TorrentLibraryBuilder builder)
  host;

  static TorrentLibraryScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TorrentLibraryScope>();

  @override
  bool updateShouldNotify(TorrentLibraryScope oldWidget) =>
      host != oldWidget.host;
}

class TorrentLibraryHost extends StatelessWidget {
  const TorrentLibraryHost({required this.builder, super.key});

  final TorrentLibraryBuilder builder;

  @override
  Widget build(BuildContext context) =>
      TorrentLibraryScope.maybeOf(context)?.host(context, builder) ??
      builder(context, const NoTorrentLibrary());
}
