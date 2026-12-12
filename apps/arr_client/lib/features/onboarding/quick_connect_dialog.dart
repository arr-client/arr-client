library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'connection_tester.dart';
import 'local_network_explanation.dart';

Future<String?> showQuickConnect(
  BuildContext context, {
  required ServiceModule module,
  required ConnectionInput input,
}) => showDialog<String>(
  context: context,
  barrierDismissible: false,
  builder: (context) => QuickConnectDialog(module: module, input: input),
);

class QuickConnectDialog extends ConsumerStatefulWidget {
  const QuickConnectDialog({
    required this.module,
    required this.input,
    this.interval = const Duration(seconds: 3),
    this.timeout = const Duration(minutes: 5),
    super.key,
  });

  final ServiceModule module;
  final ConnectionInput input;
  final Duration interval;
  final Duration timeout;

  @override
  ConsumerState<QuickConnectDialog> createState() => _QuickConnectDialogState();
}

class _QuickConnectDialogState extends ConsumerState<QuickConnectDialog>
    with WidgetsBindingObserver {
  QuickConnectRun? _run;
  InstanceHttpClient? _client;
  StreamSubscription<QuickConnectState>? _subscription;
  QuickConnectState _state = const QuickConnectStarting();
  var _generation = 0;
  var _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SchedulerBinding.instance.addPostFrameCallback((_) => unawaited(_begin()));
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _run?.suspend();
      case AppLifecycleState.resumed:
        _run?.resume();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _stop() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _run?.cancel();
    _run = null;
    _client?.close();
    _client = null;
  }

  Future<void> _begin() async {
    if (_closed) return;
    _stop();
    final generation = ++_generation;
    setState(() => _state = const QuickConnectStarting());
    final handler = switch (widget.module.sessionHandler) {
      final QuickConnectHandler handler => handler,
      _ => null,
    };
    if (handler == null) {
      _fail(const QuickConnectUnsupported());
      return;
    }
    final services = ref.read(appServicesProvider);
    final input = widget.input;
    final allowed = await mayUseNetwork(
      host: input.url.host,
      localNetwork: services.localNetwork,
      log: services.log,
      explain: () async => mounted && await explainLocalNetwork(context),
      cancelled: () => _closed || generation != _generation,
    );
    if (_closed || generation != _generation) return;
    if (!allowed) {
      _fail(const QuickConnectNetwork(PermissionDenied()));
      return;
    }
    final settings = ConnectionSettings(
      url: input.url,
      authKind: AuthKind.quickConnect,
      credential: Credential(
        basicUser: input.credential.basicUser,
        basicPassword: input.credential.basicPassword,
        customHeaders: input.credential.customHeaders,
      ),
      certPin: input.certPin,
      customCa: input.customCa,
    );
    final client = _client = InstanceHttpClient(
      settings: () async => settings,
      apiKeyHeader: widget.module.descriptor.apiKeyHeader,
      log: services.log,
      localNetwork: services.localNetwork,
      timeout: const Duration(seconds: 15),
    );
    final run = _run = QuickConnectRun(
      handler: handler,
      http: client,
      interval: widget.interval,
      timeout: widget.timeout,
      protect: (value) => value.contains('=')
          ? services.log.addCredential(Credential(sessionCookie: value))
          : services.log.addSecrets([value]),
    );
    _subscription = run.states.listen(_changed);
    run.begin();
    final lifecycle = SchedulerBinding.instance.lifecycleState;
    if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden) {
      run.suspend();
    }
  }

  void _fail(QuickConnectFailure failure) {
    if (!mounted) return;
    setState(() => _state = QuickConnectFailed(failure));
  }

  void _changed(QuickConnectState state) {
    if (!mounted) return;
    setState(() => _state = state);
    if (state is QuickConnectSignedIn) {
      final session = state.session;
      _stop();
      Navigator.of(context).pop(session);
    }
  }

  void _cancel() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = _state;
    final failure = state is QuickConnectFailed ? state.failure : null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: AlertDialog(
        scrollable: true,
        title: Text(strings.quickConnectTitle),
        content: Semantics(
          liveRegion: true,
          child: switch (state) {
            QuickConnectStarting() => _Progress(strings.quickConnectStarting),
            QuickConnectWaiting(:final code) => _Waiting(
              code: code,
              minutes: widget.timeout.inMinutes,
            ),
            QuickConnectFinishing() ||
            QuickConnectSignedIn() => _Progress(strings.quickConnectFinishing),
            QuickConnectFailed(:final failure) => _Failure(
              text: _failureText(context, failure),
            ),
          },
        ),
        actions: [
          TextButton(
            onPressed: _cancel,
            child: Text(
              failure == null
                  ? UiLocalizations.of(context).cancel
                  : strings.quickConnectClose,
            ),
          ),
          if (failure != null && _mayRetry(failure))
            FilledButton(
              onPressed: () => unawaited(_begin()),
              child: Text(strings.quickConnectTryAgain),
            ),
        ],
      ),
    );
  }

  static bool _mayRetry(QuickConnectFailure failure) => switch (failure) {
    QuickConnectExpired() ||
    QuickConnectTimedOut() ||
    QuickConnectUnavailable() ||
    QuickConnectMalformed() ||
    QuickConnectRefused() ||
    QuickConnectNetwork() => true,
    QuickConnectUnsupported() ||
    QuickConnectNotJellyfin() ||
    QuickConnectDenied() => false,
  };

  static String _failureText(
    BuildContext context,
    QuickConnectFailure failure,
  ) {
    final strings = AppLocalizations.of(context);
    return switch (failure) {
      QuickConnectExpired() => strings.quickConnectExpired,
      QuickConnectTimedOut() => strings.quickConnectTimedOut,
      QuickConnectDenied() => strings.quickConnectDenied,
      QuickConnectUnsupported() => strings.quickConnectUnsupported,
      QuickConnectNotJellyfin() => strings.quickConnectNotJellyfin,
      QuickConnectUnavailable() => strings.quickConnectUnavailable,
      QuickConnectMalformed() => strings.quickConnectMalformed,
      QuickConnectRefused() => strings.quickConnectRefused,
      QuickConnectNetwork(:final failure) => strings.quickConnectNetwork(
        failureMessage(context, failure),
      ),
    };
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(text),
      const SizedBox(height: 16),
      const LinearProgressIndicator(),
    ],
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.code, required this.minutes});

  final String code;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.quickConnectInstructions),
        const SizedBox(height: 16),
        Semantics(
          label: strings.quickConnectCodeLabel(code.split('').join(' ')),
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  code,
                  key: const ValueKey('quickConnectCode'),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(strings.quickConnectWaiting(minutes)),
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(Icons.error_outline, color: theme.colorScheme.error),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).quickConnectFailedTitle,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(text),
      ],
    );
  }
}
