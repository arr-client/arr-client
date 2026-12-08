library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/server_commands/server_commands_page.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

class FakeLibraryCommands implements LibraryCommands {
  final started = <LibraryCommand>[];

  var runningReads = 0;

  Completer<void>? runningGate;

  var statusReads = 0;

  final running = <LibraryCommand, ServerTask>{};

  ServiceFailure? runningFailure;

  ServiceFailure? startFailure;

  int? missing = 4693;

  ServiceFailure? missingFailure;

  var nextId = 100;

  final accepted = <int, Command>{};

  Command Function(int id)? status;

  @override
  Set<LibraryCommand> get libraryCommands => LibraryCommand.values.toSet();

  @override
  ServiceResult<Command> startLibraryCommand(LibraryCommand command) async {
    started.add(command);
    if (startFailure case final failure?) return Err(failure);
    final id = nextId++;
    final made = Command(
      id: id,
      name: command.name,
      status: CommandStatus.queued,
    );
    accepted[id] = made;
    return Ok(made);
  }

  @override
  ServiceResult<Map<LibraryCommand, ServerTask>>
  runningLibraryCommands() async {
    runningReads++;
    await runningGate?.future;
    if (runningFailure case final failure?) return Err(failure);
    return Ok(Map.of(running));
  }

  @override
  ServiceResult<int> missingCount() async {
    if (missingFailure case final failure?) return Err(failure);
    return Ok(missing!);
  }

  @override
  ServiceResult<Command> commandStatus(int commandId) async {
    statusReads++;
    final make = status;
    if (make != null) return Ok(make(commandId));
    return Ok(
      accepted[commandId] ??
          Command(
            id: commandId,
            name: 'x',
            status: CommandStatus.completed,
            result: CommandResult.successful,
          ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ServerTask serverTask(
  int id,
  LibraryCommand command, {
  CommandStatus status = CommandStatus.started,
}) => ServerTask(id: id, name: command.name, status: status);

class CommandsModule extends FakeModule {
  CommandsModule(
    this.commands, {
    bool movies = false,
    bool music = false,
    bool books = false,
  }) : super(
         books
             ? 'reads'
             : music
             ? 'songs'
             : movies
             ? 'films'
             : 'shows',
         itemKind: books
             ? MediaKind.author
             : music
             ? MediaKind.artist
             : movies
             ? MediaKind.movie
             : MediaKind.series,
         category: books
             ? ModuleCategory.books
             : music
             ? ModuleCategory.music
             : movies
             ? ModuleCategory.movies
             : ModuleCategory.series,
         offers: {CapabilityKind.command},
       );

  final FakeLibraryCommands commands;

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == CommandProvider ? commands as T? : null;
}

class CommandsHarness {
  CommandsHarness._(this.app, this.commands, this.id, this.name);

  final TestApp app;
  final FakeLibraryCommands commands;
  final String id;
  final String name;

  static Future<CommandsHarness> start(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    bool movies = false,
    bool music = false,
    bool books = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final commands = FakeLibraryCommands();
    final module = CommandsModule(
      commands,
      movies: movies,
      music: music,
      books: books,
    );
    final app = await TestApp.start(tester, modules: [module]);
    final name = books
        ? 'Reads'
        : music
        ? 'Songs'
        : movies
        ? 'Films'
        : 'Shows';
    final id = await app.add(module, name);
    return CommandsHarness._(app, commands, id, name);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(app.services)],
        retry: (_, _) => null,
        child: MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: ServerCommandsPage(services: [(id: id, name: name)]),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await app.stop(tester);
  }
}
