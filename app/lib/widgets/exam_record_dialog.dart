import 'package:material_ui/material_ui.dart';

import '../models/exam_record.dart';

Future<ExamRecord?> showExamRecordDialog(
  BuildContext context, {
  ExamRecord? existing,
}) {
  return showDialog<ExamRecord>(
    context: context,
    builder: (_) => _ExamRecordDialog(existing: existing),
  );
}

class _ExamRecordDialog extends StatefulWidget {
  const _ExamRecordDialog({this.existing});

  final ExamRecord? existing;

  @override
  State<_ExamRecordDialog> createState() => _ExamRecordDialogState();
}

class _ExamRecordDialogState extends State<_ExamRecordDialog> {
  late final TextEditingController _title;
  late final TextEditingController _single;
  late final TextEditingController _multi;
  late final TextEditingController _note;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final record = widget.existing;
    _title = TextEditingController(text: record?.title ?? '');
    _single = TextEditingController(text: '${record?.singleCorrect ?? 0}');
    _multi = TextEditingController(text: '${record?.multiCorrect ?? 0}');
    _note = TextEditingController(text: record?.note ?? '');
    _date = record?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _title.dispose();
    _single.dispose();
    _multi.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    final title = _title.text.trim();
    final single = int.tryParse(_single.text.trim());
    final multi = int.tryParse(_multi.text.trim());
    if (title.isEmpty) {
      setState(() => _error = '套卷名称不能为空');
      return;
    }
    if (single == null || single < 0 || single > 16) {
      setState(() => _error = '单选对题数需在 0–16');
      return;
    }
    if (multi == null || multi < 0 || multi > 17) {
      setState(() => _error = '多选对题数需在 0–17');
      return;
    }
    final now = DateTime.now();
    Navigator.of(context).pop(
      ExamRecord(
        id: widget.existing?.id ?? now.microsecondsSinceEpoch.toString(),
        title: title,
        date: DateTime(_date.year, _date.month, _date.day),
        createdAt: widget.existing?.createdAt ?? now,
        singleCorrect: single,
        multiCorrect: multi,
        linkedWrongItemIds: const [],
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.existing == null ? '记一套卷' : '编辑记录'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: '套卷名称',
                  hintText: '如 2026 真题 / 模拟卷 1',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  '${_date.year}-${_date.month.toString().padLeft(2, '0')}-'
                  '${_date.day.toString().padLeft(2, '0')}',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _single,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '单选对题数',
                        hintText: '0–16',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _multi,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '多选对题数',
                        hintText: '0–17',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '备注',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ],
    );
  }
}
