library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/composition.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../app/screens/message_page.dart';
import '../../app/screens/read_failed.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'address.dart';
import 'certificate/authority_import_screen.dart';
import 'certificate/certificate_widgets.dart';
import 'certificate/form_trust.dart';
import 'certificate/trust_section.dart';
import 'certificate_review.dart';
import 'connection_tester.dart';
import 'form_fields.dart';
import 'instance_form_controller.dart';
import 'local_network_explanation.dart';
import 'quick_connect_dialog.dart';
import 'same_server.dart';
import 'test_result.dart';

class InstanceFormScreen extends ConsumerWidget {
  const InstanceFormScreen.add({required String this.serviceType, super.key})
    : instanceId = null;

  const InstanceFormScreen.edit({required String this.instanceId, super.key})
    : serviceType = null;

  final String? serviceType;
  final String? instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final target = (serviceType: serviceType, instanceId: instanceId);
    return switch (ref.watch(formSeedProvider(target))) {
      AsyncData(value: final FormReady seed) => _InstanceForm(
        target: target,
        seed: seed,
      ),
      AsyncData(value: FormInstanceRemoved()) => MessagePage(
        message: strings.instanceRemoved,
      ),
      AsyncData(value: FormUnsupported(:final name)) => MessagePage(
        message: strings.instanceUnsupported(name),
      ),
      AsyncError(isLoading: false) => ReadFailedPage(
        onRetry: () => ref.invalidate(formSeedProvider(target)),
      ),
      _ => const LoadingPage(),
    };
  }
}

class _InstanceForm extends ConsumerStatefulWidget {
  const _InstanceForm({required this.target, required this.seed});

  final FormTarget target;
  final FormReady seed;

  @override
  ConsumerState<_InstanceForm> createState() => _InstanceFormState();
}

class _Header {
  _Header([String name = '', String value = ''])
    : name = TextEditingController(text: name),
      value = TextEditingController(text: value);

  final TextEditingController name;
  final TextEditingController value;

  bool get isEmpty => name.text.trim().isEmpty && value.text.isEmpty;

  void dispose() {
    name.dispose();
    value.dispose();
  }
}

final _sendable = RegExp(r'^[\t\x20-\x7e]*$');

bool _oneCharacterApart(String a, String b) {
  final shorter = a.length < b.length ? a.length : b.length;
  var start = 0;
  while (start < shorter && a[start] == b[start]) {
    start++;
  }
  var end = 0;
  while (end < shorter - start &&
      a[a.length - 1 - end] == b[b.length - 1 - end]) {
    end++;
  }
  return a.length - start - end <= 1 && b.length - start - end <= 1;
}

class _InstanceFormState extends ConsumerState<_InstanceForm> {
  final _form = GlobalKey<FormState>();
  final _result = GlobalKey();
  final _quickKey = GlobalKey();

  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _apiKey;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _basicUser;
  late final TextEditingController _basicPassword;
  late final List<_Header> _headers;

  late AuthKind _authKind;
  late bool _advanced;

  late final FormTrust _trust;

  var _submitted = false;

  var _httpsAdded = false;

  var _addressBefore = '';

  String? _quickSession;
  Uri? _quickUrl;
  var _quickMissing = false;
  String? _nameError;

  ServiceModule get _module => widget.seed.module;
  Instance? get _instance => widget.seed.instance;

  InstanceFormController get _controller =>
      ref.read(instanceFormProvider(widget.target).notifier);

  @override
  void initState() {
    super.initState();
    final instance = _instance;
    final credential = widget.seed.credential ?? const Credential();
    TextEditingController text([String? value]) =>
        TextEditingController(text: value);
    _name = text(widget.seed.suggestedName);
    _address = text(instance?.url.toString());
    _apiKey = text(credential.apiKey);
    _username = text(credential.username);
    _password = text(credential.password);
    _basicUser = text(credential.basicUser);
    _basicPassword = text(credential.basicPassword);
    _headers = [
      for (final MapEntry(:key, :value) in credential.customHeaders.entries)
        _Header(key, value),
    ];
    _authKind = instance?.authKind ?? _module.descriptor.authKinds.first;
    _advanced = _headers.isNotEmpty || _hasBasicAuth;
    _trust = FormTrust(instance);
    if (instance != null &&
        instance.authKind == AuthKind.quickConnect &&
        !instance.authFailed) {
      _quickSession = credential.sessionCookie;
      _quickUrl = instance.url;
    }
  }

  bool get _hasQuickSession =>
      _quickSession != null && _quickUrl != null && _quickUrl == _url;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _address,
      _apiKey,
      _username,
      _password,
      _basicUser,
      _basicPassword,
    ]) {
      controller.dispose();
    }
    for (final header in _headers) {
      header.dispose();
    }
    super.dispose();
  }

  bool get _hasBasicAuth =>
      _basicUser.text.isNotEmpty || _basicPassword.text.isNotEmpty;

  void _changed([String? _]) {
    _controller.invalidate();
    setState(() {});
  }

  ConnectionInput? _read({bool forSignIn = false}) {
    setState(() => _submitted = true);
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final hidden =
          !_advanced &&
          (_headers.any((header) => !header.isEmpty) || _hasBasicAuth);
      if (hidden) setState(() => _advanced = true);
      _reveal(() => invalid.first.context);
      return null;
    }
    final address = parseAddress(_address.text);
    if (address is! Ok<Uri, AddressProblem>) return null;
    final url = address.value;
    if (!namesScheme(_address.text)) _httpsAdded = true;
    _address.text = _addressBefore = url.toString();

    if (_authKind == AuthKind.quickConnect && !forSignIn && !_hasQuickSession) {
      setState(() => _quickMissing = true);
      _reveal(() => _quickKey.currentContext);
      return null;
    }
    final signsIn =
        _authKind == AuthKind.userPassword ||
        _authKind == AuthKind.mediaServerAccount;
    return ConnectionInput(
      url: url,
      authKind: _authKind,
      credential: Credential(
        apiKey: _authKind == AuthKind.apiKey ? _apiKey.text.trim() : null,
        username: signsIn ? _username.text.trim() : null,
        password: signsIn ? _password.text : null,
        sessionCookie: _authKind == AuthKind.quickConnect && _hasQuickSession
            ? _quickSession
            : null,
        basicUser: _hasBasicAuth ? _basicUser.text : null,
        basicPassword: _hasBasicAuth ? _basicPassword.text : null,
        customHeaders: {
          for (final header in _headers)
            if (!header.isEmpty)
              header.name.text.trim(): header.value.text.trim(),
        },
      ),
      certPin: _trust.pinFor(url),
      customCa: _trust.customCa,
      httpsAdded: _httpsAdded,
    );
  }

  void _reveal(BuildContext? Function() target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = target();
      if (context == null || !context.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          alignment: 0.5,
        ),
      );
    });
  }

  Future<void> _signInWithQuickConnect() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final input = _read(forSignIn: true);
    if (input == null) return;
    final session = await showQuickConnect(
      context,
      module: _module,
      input: input,
    );
    if (session == null || !mounted) return;
    setState(() {
      _quickSession = session;
      _quickUrl = input.url;
      _quickMissing = false;
    });
    _controller.invalidate();
  }

  Future<void> _test() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final input = _read();
    if (input == null) return;
    await _controller.test(widget.seed, input, _explainLocalNetwork);
  }

  Future<bool> _explainLocalNetwork() async {
    if (!mounted) return false;
    return explainLocalNetwork(context);
  }

  TestStatus _asSeen(TestStatus status) {
    if (status case TestFailed(
      :final input,
      failure: CertificateUntrusted(:final certificate),
    )) {
      final accepted = _trust.unprovenPin(input.url);
      if (accepted != null && accepted != certificate.sha256) {
        return TestFailed(input, CertificateChanged(certificate));
      }
    }
    return status;
  }

  Future<void> _reviewCertificate(TestFailed failed) async {
    final input = failed.input;
    final trust = await ref.read(certificateReviewProvider)(
      context,
      url: input.url,
      failure: failed.failure,
      pinned: input.certPin ?? _trust.unprovenPin(input.url),
      hasCustomCa: input.customCa != null,
    );
    if (trust == null || !mounted) return;
    if (trust.certPin case final pin?) {
      if (pin == input.certPin) return;
      _trust.accept(input.url, pin);
    } else {
      _trust.useAuthority(input.url, trust.customCa!);
    }
    _changed();
    await _test();
  }

  Uri? get _url => switch (parseAddress(_address.text)) {
    Ok(:final value) => value,
    Err() => null,
  };

  Future<void> _importAuthority() async {
    final url = _url;
    final pem = await importAuthority(
      context,
      url: url,
      replacesPin: _trust.pinShown(url) != null,
    );
    if (pem == null || !mounted) return;
    _trust.useAuthority(url, pem);
    _changed();
  }

  Future<bool?> _confirmKeeping(String pin) {
    final strings = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(strings.untriedTitle),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.untriedExplanation),
            const SizedBox(height: 16),
            Fingerprint(
              label: strings.certificateAcceptedFingerprint,
              sha256: pin,
              copy: false,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(UiLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.untriedGiveUp),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.untriedKeep),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final input = _read();
    if (input == null) return;
    String? kept;
    if (input.certPin == null) {
      if (_trust.unprovenPin(input.url) case final pin?) {
        final keep = await _confirmKeeping(pin);
        if (keep == null || !mounted) return;
        if (keep) kept = pin;
      }
    }
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _name.text.trim();
    final Result<Instance, RuleViolation> result;
    try {
      result = await _controller.save(
        widget.seed,
        name,
        input,
        keptCertPin: kept,
        removeCertPin:
            input.certPin == null &&
            kept == null &&
            _trust.gaveUpSavedPin(_instance),
      );
    } catch (error) {
      if (!mounted) return;
      final services = ref.read(appServicesProvider);
      services.log.log(
        LogLevel.warning,
        'A service could not be saved (${error.runtimeType})',
      );
      final removed = await _wasRemoved(services);
      if (!mounted) return;
      showLastingSnackBar(
        messenger,
        SnackBar(
          content: Text(removed ? strings.instanceRemoved : strings.saveFailed),
        ),
      );
      if (removed) _close();
      return;
    }
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        showLastingSnackBar(
          messenger,
          SnackBar(
            content: Text(
              _instance == null
                  ? strings.serviceAdded(value.name)
                  : strings.serviceSaved(value.name),
            ),
          ),
        );
        if (_instance == null) {
          await _welcome(value.id);
        } else {
          _close(value.id);
        }
      case Err(error: RuleViolation.nameTaken):
        setState(() => _nameError = strings.formNameTaken);
      case Err(error: RuleViolation.nameLength):
        setState(() => _nameError = strings.formNameLength);
      case Err():
        messenger.showSnackBar(SnackBar(content: Text(strings.saveFailed)));
    }
  }

  Future<void> _welcome(String id) async {
    await GoRouter.of(context).push<void>(serviceWelcomeLocation(id));
    if (mounted) _close(id);
  }

  void _close([String? savedId]) =>
      context.canPop() ? context.pop(savedId) : context.go('/');

  Future<bool> _wasRemoved(AppServices services) async {
    final id = _instance?.id;
    if (id == null) return false;
    try {
      return await services.profiles.instance(id) == null;
    } catch (_) {
      return false;
    }
  }

  String? _checkAddress(String? text) {
    final strings = AppLocalizations.of(context);
    return switch (parseAddress(text ?? '')) {
      Ok() => null,
      Err(error: AddressProblem.missing) => strings.formAddressMissing,
      Err(error: AddressProblem.invalid) => strings.formAddressInvalid,
      Err(error: AddressProblem.userInfo) => strings.formAddressUserInfo,
      Err(error: AddressProblem.queryOrFragment) => strings.formAddressQuery,
    };
  }

  String? _checkRequired(String? text, String missing) {
    final value = text?.trim() ?? '';
    if (value.isEmpty) return missing;
    return null;
  }

  String? _checkSendable(String value) => _sendable.hasMatch(value.trim())
      ? null
      : AppLocalizations.of(context).formCharacters;

  String? _checkHeaderName(_Header header) {
    final strings = AppLocalizations.of(context);
    if (header.isEmpty) return null;
    final name = header.name.text.trim();
    if (!isValidHeaderName(name)) return strings.formHeaderNameInvalid;
    final lower = name.toLowerCase();
    final same = _headers.where(
      (other) => other.name.text.trim().toLowerCase() == lower,
    );
    return same.length > 1 ? strings.formHeaderNameTwice : null;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = ref.watch(instanceFormProvider(widget.target));
    final descriptor = _module.descriptor;

    ref.listen(instanceFormProvider(widget.target), (before, after) {
      if (after.test case TestPassed(:final input)) {
        _trust.testPassed(
          input.url,
          certPin: input.certPin,
          authority: input.customCa,
        );
      }
      if (before?.test.runtimeType != after.test.runtimeType &&
          after.test is! NotTested) {
        _reveal(() => _result.currentContext);
      }
    });

    return PopScope(
      canPop: !state.isSaving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _instance == null
                ? strings.formAddTitle(descriptor.displayName)
                : strings.formEditTitle(_instance!.name),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final margin = constraints.maxWidth < 600 ? 16.0 : 24.0;
              return SingleChildScrollView(
                padding: EdgeInsets.all(margin),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _form,
                      autovalidateMode: _submitted
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      child: AbsorbPointer(
                        absorbing: state.isSaving,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ..._connectionFields(strings, descriptor),
                            const SizedBox(height: 16),
                            ..._advancedFields(strings, descriptor),
                            const SizedBox(height: 16),
                            KeyedSubtree(
                              key: _result,
                              child: TestResult(
                                status: _asSeen(state.test),
                                service: descriptor.displayName,
                                onReviewCertificate: switch (_asSeen(
                                  state.test,
                                )) {
                                  final TestFailed failed => () => unawaited(
                                    _reviewCertificate(failed),
                                  ),
                                  _ => null,
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            ..._buttons(strings, state),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _connectionFields(
    AppLocalizations strings,
    ModuleDescriptor descriptor,
  ) => [
    if (widget.seed.credentialUnreadable) ...[
      FormNote(strings.formCredentialUnreadable),
      const SizedBox(height: 16),
    ],
    EntryField(
      key: const ValueKey('address'),
      controller: _address,
      label: strings.formAddress,
      helper: strings.formAddressHelper('${descriptor.defaultPort}'),
      keyboardType: TextInputType.url,
      validator: _checkAddress,
      onChanged: (text) {
        if (!text.startsWith('https://') ||
            !_oneCharacterApart(_addressBefore, text)) {
          _httpsAdded = false;
        }
        _addressBefore = text;
        _changed();
      },
    ),
    ..._sameServerChips(strings, descriptor),
    const SizedBox(height: 16),
    if (descriptor.authKinds.length > 1) ...[
      FormHeading(strings.formSignInWith),
      RadioGroup<AuthKind>(
        groupValue: _authKind,
        onChanged: (kind) {
          if (kind == null || kind == _authKind) return;
          _authKind = kind;
          _changed();
        },
        child: Column(
          children: [
            for (final kind in descriptor.authKinds)
              RadioListTile<AuthKind>(
                contentPadding: EdgeInsets.zero,
                value: kind,
                title: Text(switch (kind) {
                  AuthKind.apiKey => strings.formApiKey,
                  AuthKind.userPassword => strings.formUserPassword,
                  AuthKind.mediaServerAccount => strings.formMediaAccount,
                  AuthKind.quickConnect => strings.formQuickConnect,
                  AuthKind.none => strings.formNoSignIn,
                }),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
    ],
    ...switch (_authKind) {
      AuthKind.apiKey => [
        EntryField(
          key: const ValueKey('apiKey'),
          controller: _apiKey,
          label: strings.formApiKey,
          helper: apiKeyHelper(strings, descriptor),
          secret: true,
          validator: (text) =>
              _checkRequired(text, strings.formApiKeyMissing) ??
              _checkSendable(text ?? ''),
          onChanged: _changed,
        ),
      ],
      AuthKind.userPassword || AuthKind.mediaServerAccount => [
        EntryField(
          key: const ValueKey('username'),
          controller: _username,
          label: strings.formUserName,
          validator: (text) =>
              _checkRequired(text, strings.formUserNameMissing),
          onChanged: _changed,
        ),
        const SizedBox(height: 16),
        EntryField(
          key: const ValueKey('password'),
          controller: _password,
          label: strings.formPassword,
          secret: true,
          validator: (text) =>
              (text ?? '').isEmpty ? strings.formPasswordMissing : null,
          onChanged: _changed,
        ),
      ],
      AuthKind.quickConnect => _quickConnectFields(strings),
      AuthKind.none => const <Widget>[],
    },
    ..._notes(descriptor, withBasicAuth: false),
    const SizedBox(height: 16),
    EntryField(
      key: const ValueKey('name'),
      controller: _name,
      label: strings.formName,
      helper: strings.formNameHelper,
      errorText: _nameError,
      validator: (text) {
        final length = (text ?? '').trim().runes.length;
        return length < 1 || length > 40 ? strings.formNameLength : null;
      },
      onChanged: (_) {
        if (_nameError != null) setState(() => _nameError = null);
      },
    ),
  ];

  List<Widget> _sameServerChips(
    AppLocalizations strings,
    ModuleDescriptor descriptor,
  ) {
    final fills = [
      for (final server in widget.seed.servers)
        (server: server, address: sameServerAddress(server, descriptor)),
    ];
    final typed = _address.text.trim();
    final untouched =
        typed.isEmpty || fills.any((fill) => fill.address == typed);
    if (fills.isEmpty || !untouched) return const [];
    return [
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (:server, :address) in fills)
            MergeSemantics(
              child: Semantics(
                hint: strings.formSameServerFills(address),
                child: OutlinedButton.icon(
                  key: ValueKey('sameServer-${server.scheme}-${server.host}'),
                  icon: const Icon(Icons.dns_outlined),
                  label: Text(strings.formSameServer(server.name)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () {
                    _address.text = _addressBefore = address;
                    _httpsAdded = false;
                    _changed();
                  },
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      FormNote(strings.formSameServerNote),
    ];
  }

  List<Widget> _quickConnectFields(AppLocalizations strings) {
    final theme = Theme.of(context);
    final signedIn = _hasQuickSession;
    return [
      FormNote(strings.formQuickConnectExplain),
      const SizedBox(height: 12),
      Row(
        key: _quickKey,
        children: [
          ExcludeSemantics(
            child: Icon(
              signedIn ? Icons.check_circle_outline : Icons.error_outline,
              color: signedIn
                  ? theme.colorScheme.primary
                  : _quickMissing
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              signedIn
                  ? strings.formQuickConnectSignedIn
                  : _quickMissing
                  ? strings.formQuickConnectNeeded
                  : strings.formQuickConnectNotSignedIn,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        key: const ValueKey('quickConnect'),
        onPressed: () => unawaited(_signInWithQuickConnect()),
        child: Text(
          signedIn
              ? strings.formQuickConnectGetNewCode
              : strings.formQuickConnectGetCode,
        ),
      ),
    ];
  }

  List<Widget> _notes(
    ModuleDescriptor descriptor, {
    required bool withBasicAuth,
  }) => [
    for (final note in descriptor.authNotes)
      if (note.authKind == _authKind &&
          note.onlyWithBasicAuth == withBasicAuth &&
          (!withBasicAuth || _hasBasicAuth)) ...[
        const SizedBox(height: 12),
        FormNote(note.text(context)),
      ],
  ];

  List<Widget> _advancedFields(
    AppLocalizations strings,
    ModuleDescriptor descriptor,
  ) => [
    Semantics(
      expanded: _advanced,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(strings.formAdvanced),
        subtitle: Text(strings.formAdvancedSummary),
        trailing: Icon(_advanced ? Icons.expand_less : Icons.expand_more),
        onTap: () => setState(() => _advanced = !_advanced),
      ),
    ),
    Visibility(
      visible: _advanced,
      maintainState: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          CertificateTrustSection(
            pin: _trust.pinShown(_url),
            customCa: _trust.customCa,
            onImport: () => unawaited(_importAuthority()),
            onForgetPin: () {
              _trust.forgetPin(_url);
              _changed();
            },
            onRemoveAuthority: () {
              _trust.removeAuthority();
              _changed();
            },
          ),
          const SizedBox(height: 24),
          FormHeading(strings.formBasicAuth),
          const SizedBox(height: 12),
          EntryField(
            key: const ValueKey('basicUser'),
            controller: _basicUser,
            label: strings.formBasicUser,
            validator: (_) {
              if (_hasBasicAuth && excludesBasicAuth(descriptor, _authKind)) {
                return strings.formBasicAuthExcluded;
              }
              return _basicUser.text.contains(':')
                  ? strings.formBasicUserColon
                  : null;
            },
            onChanged: _changed,
          ),
          const SizedBox(height: 16),
          EntryField(
            key: const ValueKey('basicPassword'),
            controller: _basicPassword,
            label: strings.formBasicPassword,
            secret: true,
            onChanged: _changed,
          ),
          ..._notes(descriptor, withBasicAuth: true),
          const SizedBox(height: 24),
          FormHeading(strings.formHeaders),
          for (final (index, header) in _headers.indexed)
            Padding(
              key: ObjectKey(header),
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EntryField(
                    key: ValueKey('headerName$index'),
                    controller: header.name,
                    label: strings.formHeaderName,
                    validator: (_) => _checkHeaderName(header),
                    onChanged: _changed,
                  ),
                  const SizedBox(height: 8),
                  EntryField(
                    key: ValueKey('headerValue$index'),
                    controller: header.value,
                    label: strings.formHeaderValue,
                    secret: true,
                    validator: (text) => _checkSendable(text ?? ''),
                    onChanged: _changed,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      icon: const Icon(Icons.remove_circle_outline),
                      label: Text(strings.formRemoveHeader),
                      onPressed: () {
                        _headers.remove(header);
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => header.dispose(),
                        );
                        _changed();
                      },
                    ),
                  ),
                ],
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(strings.formAddHeader),
              onPressed: () => setState(() => _headers.add(_Header())),
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _buttons(AppLocalizations strings, InstanceFormState state) {
    final save = state.isSaving ? null : () => unawaited(_save());
    final test = state.isSaving ? null : () => unawaited(_test());
    final adding = _instance == null;
    Widget? secondary(String label, VoidCallback? onPressed) =>
        OutlinedButton(onPressed: onPressed, child: Text(label));
    final (Widget primary, Widget? other) = switch (state.test) {
      NotTested() => (
        FilledButton(onPressed: test, child: Text(strings.formTest)),
        adding ? null : secondary(strings.formSaveUntested, save),
      ),
      Testing() => (
        FilledButton(onPressed: null, child: Text(strings.formTest)),
        secondary(strings.formStopTest, _controller.invalidate),
      ),
      TestPassed() => (
        FilledButton(
          onPressed: save,
          child: Text(adding ? strings.formAdd : strings.formSave),
        ),
        null,
      ),
      TestFailed() => (
        FilledButton(onPressed: test, child: Text(strings.formTestAgain)),
        secondary(strings.formSaveAnyway, save),
      ),
    };
    return [
      if (state.isSaving) ...[
        LinearProgressIndicator(semanticsLabel: strings.formSaving),
        const SizedBox(height: 8),
      ],
      primary,
      if (other != null) ...[const SizedBox(height: 8), other],
    ];
  }
}
