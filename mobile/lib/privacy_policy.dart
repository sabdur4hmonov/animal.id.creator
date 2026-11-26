import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'field_store.dart';
import 'localization.dart';

const privacyVersion = 'pilot-v1';

class PrivacyConsentStore {
  PrivacyConsentStore({Future<Directory> Function()? root})
    : root = root ?? _nativeRoot;
  final Future<Directory> Function() root;

  static Future<Directory> _nativeRoot() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/consent');

  Future<bool> accepted() async {
    final directory = await root();
    if (!await directory.exists()) return false;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File ||
          !RegExp(
            r'^operator-[a-f0-9]{32}\.json$',
          ).hasMatch(entity.uri.pathSegments.last)) {
        continue;
      }
      try {
        if (await entity.length() > 4096) continue;
        final value = jsonDecode(await entity.readAsString());
        if (value is Map &&
            value['type'] == 'operator_consent' &&
            value['policy_version'] == privacyVersion &&
            value['accepted'] == true &&
            DateTime.tryParse('${value['accepted_at']}')?.isUtc == true &&
            AppLanguage.values.any((item) => item.code == value['language'])) {
          return true;
        }
      } on FormatException {
        // Retain damaged evidence and require a fresh explicit acknowledgement.
      }
    }
    return false;
  }

  Future<void> accept(AppLanguage language) async {
    final directory = await root();
    await directory.create(recursive: true);
    final target = File('${directory.path}/operator-${randomFieldKey()}.json');
    final stage = File('${target.path}.next');
    await stage.create(exclusive: true);
    if (await FileSystemEntity.type(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FileSystemException('Consent record already exists');
    }
    await stage.writeAsString(
      jsonEncode({
        'type': 'operator_consent',
        'policy_version': privacyVersion,
        'accepted': true,
        'accepted_at': DateTime.now().toUtc().toIso8601String(),
        'language': language.code,
      }),
      flush: true,
    );
    await stage.rename(target.path);
  }
}

Map<String, dynamic> ownerConsentEvidence({
  required String language,
  required DateTime at,
}) => {
  'owner_consent_obtained': true,
  'policy_version': privacyVersion,
  'recorded_at': at.toUtc().toIso8601String(),
  'language': language,
};

Map<String, dynamic>? decodeOwnerConsent(Object? evidence) {
  if (evidence == null) return null;
  if (evidence is! Map ||
      evidence.length != 4 ||
      evidence['owner_consent_obtained'] != true ||
      !RegExp(
        r'^pilot-v[1-9][0-9]*$',
      ).hasMatch('${evidence['policy_version']}') ||
      !AppLanguage.values.any((item) => item.code == evidence['language']) ||
      DateTime.tryParse('${evidence['recorded_at']}')?.isUtc != true) {
    throw const FormatException('Invalid owner consent evidence');
  }
  return Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(evidence));
}

Map<String, dynamic> ownerConsentHere(BuildContext context) =>
    ownerConsentEvidence(
      language: AppLanguage.forLocale(Localizations.localeOf(context)).code,
      at: DateTime.now(),
    );

const missingOwnerConsent = UiText('Confirm the owner has given consent');

class OwnerConsentCheck extends StatelessWidget {
  const OwnerConsentCheck({super.key, required this.value, this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    value: value,
    onChanged: onChanged == null
        ? null
        : (checked) => onChanged!(checked == true),
    title: const FieldText(UiText('Owner consent obtained')),
  );
}

class PrivacyGate extends StatefulWidget {
  const PrivacyGate({super.key, required this.store, required this.child});

  final PrivacyConsentStore? store;
  final Widget child;

  @override
  State<PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<PrivacyGate> {
  late Future<bool>? consent = widget.store?.accepted();

  @override
  Widget build(BuildContext context) {
    final current = consent;
    if (current == null) return widget.child;
    return FutureBuilder<bool>(
      future: current,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == true) return widget.child;
        return PrivacyPolicyScreen(
          accept: (language) async {
            await widget.store!.accept(language);
            if (mounted) {
              setState(() {
                consent = Future.value(true);
              });
            }
          },
        );
      },
    );
  }
}

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key, this.accept});
  final Future<void> Function(AppLanguage)? accept;

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  late final content = rootBundle
      .loadString('assets/privacy/$privacyVersion.json')
      .then(jsonDecode);
  bool saving = false;
  bool failed = false;

  Future<void> _accept(AppLanguage language) async {
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await widget.accept!(language);
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = AppLanguage.forLocale(Localizations.localeOf(context));
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 92,
        title: const FieldText(UiText('Privacy policy')),
      ),
      body: FutureBuilder<Object?>(
        future: content,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: FieldText(UiText('Privacy policy could not load')),
            );
          }
          final policy = snapshot.data as Map?;
          if (policy == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final copy = policy['languages'][language.code] as Map;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.accept != null) const LanguageSettings(),
              Text('${policy['version']} · ${policy['effective']}'),
              for (final section in copy['sections'] as List) ...[
                const SizedBox(height: 18),
                Text(
                  section[0] as String,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(section[1] as String),
              ],
              const SizedBox(height: 12),
              SelectableText(policy['source_url'] as String),
              if (widget.accept != null) ...[
                const SizedBox(height: 14),
                if (failed)
                  const FieldText(
                    UiText('Privacy acknowledgement could not be saved'),
                  ),
                FilledButton(
                  onPressed: saving ? null : () => _accept(language),
                  child: const FieldText(
                    UiText('I agree to process records for this pilot'),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
