library;

import 'package:arr_client/features/onboarding/service_choices.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_server.dart';
import 'harness.dart';

extension Flows on AppHarness {
  Finder get moreButton =>
      find.widgetWithText(OutlinedButton, strings.queueMore);

  Future<void> chooseFromMore(String label) async {
    await reveal(moreButton, up: true);
    await tap(moreButton);
    await tap(find.widgetWithText(MenuItemButton, label));
  }

  Finder barAt(double value) => find.byWidgetPredicate(
    (widget) =>
        widget is LinearProgressIndicator &&
        widget.value != null &&
        (widget.value! - value).abs() < 0.001,
  );

  Future<void> openAddForm(String service) async {
    if (find.text(strings.emptyHomeTitle).evaluate().isEmpty) {
      await tap(find.text(strings.addService));
    }
    final card = find.descendant(
      of: find.widgetWithText(ServiceChoiceCard, service).last,
      matching: find.text(service),
    );
    await waitFor(card);
    await tap(card);
    await waitFor(find.byKey(const ValueKey('address')));
  }

  Future<void> fillForm({String? address, String? apiKey, String? name}) async {
    if (address != null) await enter('address', address);
    if (apiKey != null) await enter('apiKey', apiKey);
    if (name != null) await enter('name', name);
  }

  Future<void> testConnection(String expected) async {
    final first = button(strings.formTest);
    await tap(first.evaluate().isEmpty ? button(strings.formTestAgain) : first);
    await waitFor(find.text(expected));
  }

  Future<void> closeForm(String label) async {
    await tap(button(label));
    final form = find.byKey(const ValueKey('address'));
    final welcome = find.text(strings.serviceWelcomeOpenHome);
    await waitUntil(
      () => form.evaluate().isEmpty || welcome.evaluate().isNotEmpty,
      reason: 'the form to close or the welcome to open',
    );
    if (welcome.evaluate().isNotEmpty) await back();
    await waitUntilGone(form);
  }

  Future<void> addService(
    String service, {
    required String address,
    required String apiKey,
    required String version,
    String? name,
  }) async {
    await openAddForm(service);
    await fillForm(address: address, apiKey: apiKey, name: name);
    await testConnection(strings.testPassed(service, version));
    await closeForm(strings.formAdd);
  }

  Future<String> connect(
    String type,
    String name,
    FakeServer server, {
    required String apiKey,
    String? profileId,
  }) async {
    final added = await services.profiles.addInstance(
      profileId ?? (await services.preferences.read()).activeProfileId!,
      InstanceDraft(
        name: name,
        serviceType: type,
        url: Uri.parse(server.address),
        authKind: AuthKind.apiKey,
      ),
      credential: Credential(apiKey: apiKey),
    );
    final id = (added as Ok<Instance, RuleViolation>).value.id;
    await services.registry.refresh();
    if (profileId == null) {
      final end = DateTime.now().add(const Duration(seconds: 30));
      while ((await services.profiles.instance(id))!.lastProbe == null) {
        if (DateTime.now().isAfter(end)) fail('$name was not probed');
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle();
    }
    return id;
  }

  Future<void> openTab(String label) => tap(find.widgetWithText(Tab, label));

  Future<void> openCountedTab(String label) => tap(
    find.ancestor(of: find.textContaining(label), matching: find.byType(Tab)),
  );

  Future<void> showWantedAsList() async {
    await tap(find.byTooltip(strings.wantedMoreOptions));
    await tap(find.text(strings.wantedLayoutList));
  }

  Future<void> startSelectingWanted() async {
    await reveal(find.byTooltip(strings.wantedMoreOptions), up: true);
    await tap(find.byTooltip(strings.wantedMoreOptions));
    await tap(find.text(strings.wantedSelect));
  }

  Finder get lookForThese =>
      find.widgetWithText(FilledButton, strings.wantedSearchAll);

  Future<void> reveal(Finder finder, {bool up = false}) async {
    final vertical = find
        .byElementPredicate(
          (element) => switch (element.widget) {
            Scrollable(axisDirection: AxisDirection.down) =>
              element.findAncestorWidgetOfExactType<SnackBar>() == null,
            _ => false,
          },
        )
        .hitTestable();
    await waitFor(vertical);
    await tester.scrollUntilVisible(
      finder,
      up ? -300 : 300,
      scrollable: vertical.last,
    );
    await settle();
  }

  Future<void> waitForPoster(Finder within) => waitUntil(
    () => tester
        .widgetList<RawImage>(
          find.descendant(of: within, matching: find.byType(RawImage)),
        )
        .any((raw) => raw.image != null),
    reason: 'a poster',
  );

  Future<void> goTo(String label) => tap(destination(label));

  Future<void> openServices() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreServices));
    await waitFor(find.byTooltip(strings.manageProfiles));
  }

  Future<void> editService(String name) async {
    await tap(find.widgetWithText(ListTile, name).first);
    await waitFor(find.byKey(const ValueKey('address')));
  }

  Future<void> serviceAction(String name, String action) async {
    await tap(find.byTooltip(strings.serviceOptions(name)));
    await tap(find.text(action));
  }

  Future<void> profileAction(String name, String action) async {
    await tap(find.byTooltip(strings.profileOptions(name)));
    await tap(find.text(action));
  }

  Future<void> switchProfile(String name) async {
    await goTo(strings.navHome);
    await tap(find.byTooltip(strings.chooseProfile));
    await tap(
      find.ancestor(
        of: find.text(name),
        matching: find.byWidgetPredicate(
          (widget) => widget is CheckedPopupMenuItem,
        ),
      ),
    );
    await waitFor(activeProfile(name));
  }

  Finder activeProfile(String name) => find.descendant(
    of: find.byTooltip(strings.chooseProfile),
    matching: find.text(name),
  );
}
