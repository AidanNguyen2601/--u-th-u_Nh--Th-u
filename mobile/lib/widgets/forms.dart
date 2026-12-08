import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';

/// Mo ta 1 truong trong hop thoai nhap lieu
class F {
  final String key, label;
  final String type; // text | multiline | num | date | bool | select
  final bool required;
  final List<MapEntry<String, String>> options;
  final dynamic initial;
  const F(this.key, this.label, {this.type = 'text', this.required = false, this.options = const [], this.initial});
}

/// Hop thoai form dung chung; tra ve Map gia tri hoac null neu huy
Future<Map<String, dynamic>?> showForm(BuildContext context, String title, List<F> fields, {String? ok, String? intro}) {
  ok ??= 'Xác nhận'.tr;
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => _FormSheet(title: title, fields: fields, ok: ok!, intro: intro),
  );
}

class _FormSheet extends StatefulWidget {
  final String title, ok;
  final String? intro;
  final List<F> fields;
  const _FormSheet({required this.title, required this.fields, required this.ok, this.intro});
  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final Map<String, dynamic> _v = {};
  final Map<String, TextEditingController> _c = {};
  String? _err;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      _v[f.key] = f.initial;
      if (['text', 'multiline', 'num'].contains(f.type)) _c[f.key] = TextEditingController(text: f.initial == null ? '' : '${f.initial}');
    }
  }

  void _submit() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      dynamic v = _c.containsKey(f.key) ? _c[f.key]!.text.trim() : _v[f.key];
      if (f.type == 'num' && v is String) v = v.isEmpty ? null : num.tryParse(v.replaceAll(' ', '').replaceAll(',', '.'));
      if (v is String && v.isEmpty) v = null;
      if (f.required && v == null) {
        setState(() => _err = trf('Cần nhập: {0}', [f.label]));
        return;
      }
      out[f.key] = v;
    }
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy)),
          if (widget.intro != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(widget.intro!, style: const TextStyle(color: AppColors.text2))),
          const SizedBox(height: 12),
          for (final f in widget.fields) Padding(padding: const EdgeInsets.only(bottom: 12), child: _field(f)),
          if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_err!, style: const TextStyle(color: AppColors.danger))),
          Row(children: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text('Hủy'.tr)),
            const Spacer(),
            FilledButton(onPressed: _submit, child: Text(widget.ok)),
          ]),
        ]),
      ),
    );
  }

  Widget _field(F f) {
    final label = f.required ? '${f.label} *' : f.label;
    switch (f.type) {
      case 'bool':
        return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(f.label), value: _v[f.key] == true, onChanged: (x) => setState(() => _v[f.key] = x));
      case 'select':
        return DropdownButtonFormField<String>(
          initialValue: _v[f.key] as String?,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final o in f.options) DropdownMenuItem(value: o.key, child: Text(o.value, overflow: TextOverflow.ellipsis))],
          onChanged: (x) => setState(() => _v[f.key] = x),
        );
      case 'date':
        return InkWell(
          onTap: () async {
            final init = DateTime.tryParse('${_v[f.key] ?? ''}') ?? DateTime.now();
            final d = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2035));
            if (d != null) setState(() => _v[f.key] = isoDate(d));
          },
          child: InputDecorator(
            decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event)),
            child: Text(_v[f.key] == null ? 'Chọn ngày'.tr : fmtDate(_v[f.key])),
          ),
        );
      default:
        return TextField(
          controller: _c[f.key],
          maxLines: f.type == 'multiline' ? 4 : 1,
          keyboardType: f.type == 'num' ? const TextInputType.numberWithOptions(decimal: true) : null,
          decoration: InputDecoration(labelText: label),
        );
    }
  }
}
