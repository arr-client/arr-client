library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'event_style.dart';
import 'status_logic.dart';
import 'status_text.dart';

Future<void> showEventDetails(BuildContext context, ServerLogEntry entry) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => EventDetails(entry),
    );

class EventDetails extends StatelessWidget {
  const EventDetails(this.entry, {super.key});

  final ServerLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = eventStyle(context, strings, entry.level);
    final time = entry.time;
    final source = entry.logger;
    final message = entry.message.isEmpty
        ? strings.sysEventNoMessage
        : boundedText(entry.message);
    final exception = entry.exception;
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              margin,
              0,
              margin,
              16 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Row(
                    children: [
                      Icon(style.icon, color: style.colors.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          style.word,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (time != null || entry.timeText != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      strings.sysEventTime(
                        time == null
                            ? entry.timeText!
                            : whenText(context, time),
                      ),
                    ),
                  ),
                if (source != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(strings.sysEventSource(source)),
                  ),
                _Block(
                  heading: strings.sysEventMessageHeading,
                  text: message,
                  copy: strings.sysEventCopy,
                  source: entry.message,
                ),
                if (exception != null)
                  _Block(
                    heading: strings.sysEventExceptionHeading,
                    text: boundedText(exception),
                    copy: strings.sysEventCopyException,
                    source: exception,
                    monospace: true,
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(strings.historyDetailClose),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.heading,
    required this.text,
    required this.copy,
    required this.source,
    this.monospace = false,
  });

  final String heading;
  final String text;
  final String copy;
  final String source;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(heading, style: theme.textTheme.titleMedium),
          ),
        ),
        Text(
          text,
          style: monospace
              ? theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace')
              : theme.textTheme.bodyMedium,
        ),
        if (isShortened(source))
          Text(
            strings.sysEventShortened(eventTextCap),
            style: theme.textTheme.bodySmall,
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CopyButton(label: copy, text: boundedText(source)),
        ),
      ],
    );
  }
}

class CopyButton extends StatefulWidget {
  const CopyButton({required this.label, required this.text, super.key});

  final String label;
  final String text;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: TextButton.icon(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        icon: Icon(_copied ? Icons.check : Icons.copy_outlined),
        label: Text(_copied ? strings.sysEventCopied : widget.label),
        onPressed: () => unawaited(_copy()),
      ),
    );
  }
}
