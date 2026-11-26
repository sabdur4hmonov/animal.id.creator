import 'package:flutter/material.dart';

import 'local_registration.dart';
import 'localization.dart';
import 'sync_gate.dart';

class BackgroundSyncScreen extends StatefulWidget {
  const BackgroundSyncScreen({super.key, required this.registration});
  final LocalRegistration registration;

  @override
  State<BackgroundSyncScreen> createState() => _BackgroundSyncScreenState();
}

class _BackgroundSyncScreenState extends State<BackgroundSyncScreen> {
  Map<String, dynamic> settings = {};
  bool busy = true;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool? enable, bool? wifi}) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (enable != null || wifi != null) {
        await syncChannel.invokeMethod<void>('configure', {
          'enabled': enable ?? (settings['enabled'] == true),
          'wifiOnly': wifi ?? (settings['wifiOnly'] != false),
        });
      }
      settings =
          await syncChannel.invokeMapMethod<String, dynamic>('settings') ?? {};
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEnable =
        widget.registration.configured &&
        widget.registration.catalog.store.operatorId ==
            widget.registration.operatorId &&
        settings['available'] == true;
    final enabled = settings['enabled'] == true;
    final last = settings['lastRun'] as int? ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const FieldText(UiText('Background sync')),
        toolbarHeight: 92,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const FieldText(
            UiText(
              'Sync sends existing server-linked records when the network allows it. Register new animals yourself.',
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          if (failed)
            const FieldText(
              UiText('Background sync settings could not be read or saved'),
            ),
          if (!canEnable)
            const FieldText(
              UiText('Set a server and operator key to enable background sync'),
            ),
          SwitchListTile(
            value: enabled,
            onChanged: busy || (!canEnable && !enabled)
                ? null
                : (value) => _load(enable: value),
            title: const FieldText(UiText('Send records in the background')),
          ),
          SwitchListTile(
            value: settings['wifiOnly'] != false,
            onChanged: busy || !canEnable
                ? null
                : (value) => _load(wifi: value),
            title: const FieldText(UiText('Wi-Fi only')),
          ),
          if (last > 0)
            FieldText(
              UiText('Last background sync: {0}', [
                DateTime.fromMillisecondsSinceEpoch(
                  last,
                ).toLocal().toString().substring(0, 16),
              ]),
            )
          else
            const FieldText(UiText('Background sync has not run yet')),
          FieldText(
            UiText('Background sync errors: {0}', [settings['errors'] ?? 0]),
          ),
          TextButton(
            onPressed: busy ? null : () => _load(),
            child: const FieldText(UiText('Refresh sync status')),
          ),
        ],
      ),
    );
  }
}
