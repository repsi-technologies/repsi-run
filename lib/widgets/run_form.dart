import 'package:material_ui/material_ui.dart';

import '../models/run.dart';

/// The details a runner adds to a run: title, type, effort and notes.
class RunForm extends StatefulWidget {
  const RunForm({super.key, required this.run, required this.saveLabel, required this.onSave});

  final Run run;
  final String saveLabel;
  final Future<void> Function(Run run) onSave;

  @override
  State<RunForm> createState() => _RunFormState();
}

class _RunFormState extends State<RunForm> {
  late final TextEditingController _title = TextEditingController(text: widget.run.title);
  late final TextEditingController _notes = TextEditingController(text: widget.run.notes);
  late RunType _type = widget.run.type;
  late int? _effort = widget.run.effort;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final title = _title.text.trim();
    await widget.onSave(
      widget.run.copyWith(
        title: title.isEmpty ? widget.run.title : title,
        notes: _notes.text.trim(),
        type: _type,
        effort: _effort,
      ),
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        const Text('Type of run'),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final type in RunType.values)
              ChoiceChip(
                label: Text(type.label),
                selected: type == _type,
                onSelected: (_) => setState(() => _type = type),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(_effort == null ? 'How hard did it feel?' : 'Effort: $_effort out of 10'),
        Slider(
          value: (_effort ?? 5).toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: '${_effort ?? 5}',
          onChanged: (value) => setState(() => _effort = value.round()),
        ),
        TextField(
          controller: _notes,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Notes', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save, child: Text(widget.saveLabel)),
      ],
    );
  }
}
