import 'package:flutter/material.dart';

import 'birth_records.dart';
import 'local_profiles.dart';
import 'local_registration.dart';
import 'localization.dart';

class BirthScreen extends StatefulWidget {
  const BirthScreen({
    super.key,
    required this.catalog,
    required this.profile,
    this.registration,
  });
  final ProfileCatalog catalog;
  final LocalProfile profile;
  final LocalRegistration? registration;

  @override
  State<BirthScreen> createState() => _BirthScreenState();
}

class _BirthScreenState extends State<BirthScreen> {
  late final records = BirthRecords(
    widget.catalog.store,
    widget.profile.animal['species'] as String,
  );
  List<Map<String, dynamic>> history = [];
  Map<String, Map<String, dynamic>> related = {};
  bool busy = true;
  UiText? status;
  String get label => widget.profile.id;

  @override
  void initState() {
    super.initState();
    _perform(() async {});
  }

  Future<void> _perform(Future<void> Function() action) async {
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await action();
      history = await records.history(label);
      related = await records.latest();
    } catch (error) {
      final message = switch (error) {
        FormatException(:final message) => UiText(message),
        StateError(:final message) => UiText(message),
        _ => userError(error),
      };
      status = UiText('Action failed: {0}', [message]);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _edit() async {
    final prior = history.lastOrNull;
    var date = prior?['birth_date'] as String? ?? '';
    var sex = prior?['sex'] as String? ?? 'unknown';
    var precision = prior?['precision'] as String? ?? 'estimated';
    var breed = prior?['breed'] as String? ?? '';
    var notes = prior?['notes'] as String? ?? '';
    var mother = prior?['mother_label'] as String? ?? '';
    final form = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const FieldText(UiText('Birth record')),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: date,
                  onChanged: (v) => date = v.trim(),
                  maxLength: 10,
                  decoration: _input(dialog, 'Birth date YYYY-MM-DD'),
                  validator: (v) =>
                      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v ?? '')
                      ? null
                      : const UiText(
                          'Enter a date as YYYY-MM-DD',
                        ).resolve(dialog),
                ),
                _choice(dialog, 'Birth date precision', precision, const {
                  'estimated': 'Estimated date',
                  'exact': 'Exact date',
                }, (v) => precision = v),
                _choice(dialog, 'Animal sex', sex, const {
                  'unknown': 'Unknown',
                  'female': 'Female',
                  'male': 'Male',
                }, (v) => sex = v),
                TextFormField(
                  initialValue: breed,
                  maxLength: 120,
                  onChanged: (v) => breed = v,
                  decoration: _input(dialog, 'Breed'),
                ),
                TextFormField(
                  initialValue: mother,
                  maxLength: 64,
                  onChanged: (v) => mother = v.trim().toUpperCase(),
                  decoration: _input(dialog, 'Mother’s saved L-ID (optional)'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ||
                          (widget.catalog
                                      .get(v!.trim().toUpperCase())
                                      ?.animal['species'] ==
                                  widget.profile.animal['species'] &&
                              v.trim().toUpperCase() != label)
                      ? null
                      : const UiText(
                          'Choose a saved animal for the mother',
                        ).resolve(dialog),
                ),
                TextFormField(
                  initialValue: notes,
                  maxLength: 1000,
                  maxLines: 2,
                  onChanged: (v) => notes = v,
                  decoration: _input(dialog, 'Notes'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const FieldText(UiText('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: const FieldText(UiText('Save record')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _perform(() async {
      await records.save(
        label: label,
        birthDate: date,
        precision: precision,
        sex: sex,
        breed: breed,
        notes: notes,
        mother: mother.isEmpty ? null : mother,
        expectedPrevious: prior?['key'] as String?,
      );
    });
  }

  InputDecoration _input(BuildContext context, String key) =>
      InputDecoration(labelText: UiText(key).resolve(context));

  Widget _choice(
    BuildContext context,
    String name,
    String value,
    Map<String, String> choices,
    ValueChanged<String> onChange,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    itemHeight: null,
    decoration: _input(context, name),
    items: [
      for (final item in choices.entries)
        DropdownMenuItem(value: item.key, child: FieldText(UiText(item.value))),
    ],
    onChanged: (item) {
      if (item != null) onChange(item);
    },
  );

  @override
  Widget build(BuildContext context) {
    final registration = widget.registration;
    final children = related.values.where(
      (event) => event['mother_label'] == label,
    );
    return Scaffold(
      appBar: AppBar(
        title: const FieldText(UiText('Birth record')),
        toolbarHeight: 92,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(label),
          if (busy) const LinearProgressIndicator(),
          if (status != null) FieldText(status!),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton(
                onPressed: busy ? null : _edit,
                child: FieldText(
                  UiText(
                    history.isEmpty
                        ? 'Add birth record'
                        : 'Add correcting record',
                  ),
                ),
              ),
              if (registration != null)
                OutlinedButton(
                  onPressed: busy || !registration.configured
                      ? null
                      : () => _perform(() async {
                          final count = await records.sync(label, registration);
                          status = UiText('Birth records sent: {0}', [count]);
                        }),
                  child: const FieldText(UiText('Sync birth history')),
                ),
            ],
          ),
          for (final row in history.reversed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${row['birth_date']}'),
                    FieldText(
                      UiText(
                        row['precision'] == 'exact'
                            ? 'Exact date'
                            : 'Estimated date',
                      ),
                    ),
                    FieldText(
                      UiText(switch (row['sex']) {
                        'female' => 'Female',
                        'male' => 'Male',
                        _ => 'Unknown',
                      }),
                    ),
                    if ((row['breed'] as String).isNotEmpty)
                      FieldText(UiText('Breed: {0}', [row['breed']])),
                    if (row['mother_label'] != null)
                      FieldText(UiText('Mother: {0}', [row['mother_label']])),
                    if ((row['notes'] as String).isNotEmpty)
                      Text(row['notes'] as String),
                    if (row['correction_of'] != null)
                      const FieldText(UiText('Correcting record')),
                  ],
                ),
              ),
            ),
          if (children.isNotEmpty) ...[
            const FieldText(UiText('Offspring')),
            for (final child in children)
              Text('${child['label']} · ${child['birth_date']}'),
          ],
        ],
      ),
    );
  }
}
