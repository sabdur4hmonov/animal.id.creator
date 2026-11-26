import 'dart:convert';
import 'dart:io';

import 'package:biolivestock_capture/localization.dart';
import 'package:biolivestock_capture/privacy_policy.dart';
import 'package:biolivestock_capture/registry_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture_screen_test.dart' show waitFor;
import 'field_home_test.dart' show localized;
import 'helpers/design_capture.dart';

void main() {
  setUpAll(loadDesignFonts);
  testWidgets(
    'startup opens collection only after the policy receipt is saved',
    (tester) async {
      rootBundle.clear();
      await tester.runAsync(() async {
        await rootBundle.loadString('assets/privacy/$privacyVersion.json');
        await rootBundle.loadString('assets/l10n/en.json');
      });
      final base = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('chorvam_consent_gate_'),
      ))!;
      addTearDown(() => base.delete(recursive: true));
      final consent = PrivacyConsentStore(
        root: () async => Directory('${base.path}/consent'),
      );
      final app = localized(
        PrivacyGate(store: consent, child: const Text('Collection fixture')),
        AppLanguage.english,
      );
      await tester.pumpWidget(app);
      await waitFor(tester, find.byType(ListView));
      final collection = find.text('Collection fixture');
      expect(collection, findsNothing);
      final acknowledge = tester.widget<PrivacyPolicyScreen>(
        find.byType(PrivacyPolicyScreen),
      );
      await tester.runAsync(() => acknowledge.accept!(AppLanguage.english));
      await waitFor(tester, collection);
      expect(await tester.runAsync(consent.accepted), isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pumpWidget(app);
      await waitFor(tester, collection);
      expect(find.byType(PrivacyPolicyScreen), findsNothing);
    },
  );

  test(
    'operator agreements are versioned and append-only across reopen',
    () async {
      final root = await Directory.systemTemp.createTemp('chorvam_consent_');
      addTearDown(() => root.delete(recursive: true));
      final store = PrivacyConsentStore(root: () async => root);
      expect(await store.accepted(), isFalse);
      await store.accept(AppLanguage.uzLatin);
      final original = (await root.list().toList()).whereType<File>().single;
      final content = await original.readAsString();
      expect(jsonDecode(content)['policy_version'], privacyVersion);
      expect(
        await PrivacyConsentStore(root: () async => root).accepted(),
        isTrue,
      );
      await store.accept(AppLanguage.english);
      expect(await original.readAsString(), content);
      expect(await root.list().length, 2);
    },
  );

  test(
    'an operator attestation belongs to the frozen journal, outside its API body',
    () {
      const key = '0123456789abcdef0123456789abcdef';
      final evidence = ownerConsentEvidence(
        language: 'en',
        at: DateTime.utc(2026, 11, 26),
      );
      final request = RegistryRequest(
        key,
        'http://fixture.invalid',
        'SYNTHETIC',
        registryRoot,
        {
          'species': 'cattle',
          'owner': {'owner_id': 'SYNTHETIC', 'name': 'Synthetic owner'},
        },
        ownerConsent: evidence,
      );
      final saved = RegistryRequest.decode(request.toJson(), key);
      expect(saved.ownerConsent, evidence);
      expect(saved.body, isNot(contains('owner_consent')));
      expect(() => saved.ownerConsent!.clear(), throwsUnsupportedError);
      expect(
        () => decodeOwnerConsent({...evidence, 'recorded_at': ''}),
        throwsFormatException,
      );
    },
  );

  for (final language in AppLanguage.values) {
    testWidgets(
      'policy and explicit consent fit large text in ${language.code}',
      (tester) async {
        rootBundle.clear();
        await tester.runAsync(
          () => rootBundle.loadString('assets/privacy/$privacyVersion.json'),
        );
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        AppLanguage? accepted;
        await tester.pumpWidget(
          localized(
            PrivacyPolicyScreen(accept: (value) async => accepted = value),
            language,
            scale: 2,
          ),
        );
        await waitFor(tester, find.byType(ListView));
        final button = find.byType(FilledButton);
        await tester.scrollUntilVisible(
          button,
          200,
          maxScrolls: 70,
          scrollable: find.byType(Scrollable).first,
        );
        expect(accepted, isNull);
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(accepted, language);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
