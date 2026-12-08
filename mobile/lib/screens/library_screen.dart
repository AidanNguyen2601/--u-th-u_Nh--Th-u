import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// P08 Thu vien: ho so nang luc, chung chi (canh bao het han)
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _cat = '';
  Key _k = UniqueKey();

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      key: _k,
      load: () => Api.I.get('/library', {'category': _cat}),
      builder: (c, d, reload) {
        final items = List<Map<String, dynamic>>.from(d['items']);
        final cats = Map<String, dynamic>.from(d['categories']);
        final canEdit = d['canEdit'] == true;
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: canEdit ? FloatingActionButton(onPressed: () => _edit(c, cats, null), child: const Icon(Icons.add)) : null,
          body: ListView(padding: const EdgeInsets.only(bottom: 80), children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                ChoiceChip(label: Text('Tất cả'.tr), selected: _cat.isEmpty, onSelected: (_) => setState(() { _cat = ''; _k = UniqueKey(); })),
                for (final e in cats.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(label: Text('${e.value}'), selected: _cat == e.key, onSelected: (_) => setState(() { _cat = e.key; _k = UniqueKey(); })),
                  ),
              ]),
            ),
            if (items.isEmpty) EmptyView('Không có hồ sơ'.tr),
            for (final i in items)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  title: Text('${i['code']} · ${i['name']}'),
                  subtitle: Text(trf('{0} · {1}\nHết hạn: {2}', [i['categoryName'], i['issuer'] ?? '', fmtDate(i['expiryDate'])])),
                  isThreeLine: true,
                  trailing: Badge2('${i['expiry']['label']}', tone: i['expiry']['tone']),
                  onTap: canEdit ? () => _edit(c, cats, i) : null,
                ),
              ),
          ]),
        );
      },
    );
  }

  Future<void> _edit(BuildContext c, Map<String, dynamic> cats, Map<String, dynamic>? i) async {
    final r = await showForm(c, i == null ? 'Thêm hồ sơ năng lực'.tr : trf('Sửa {0}', [i['code']]), [
      F('code', 'Mã hồ sơ'.tr, required: true, initial: i?['code']),
      F('name', 'Tên hồ sơ'.tr, required: true, initial: i?['name']),
      F('category', 'Nhóm'.tr, type: 'select', required: true, options: [for (final e in cats.entries) MapEntry(e.key, '${e.value}')], initial: i?['category']),
      F('issuer', 'Nơi cấp'.tr, initial: i?['issuer']),
      F('issuedAt', 'Ngày cấp'.tr, type: 'date', initial: i?['issuedAt']),
      F('expiryDate', 'Ngày hết hạn'.tr, type: 'date', initial: i?['expiryDate']),
      F('note', 'Ghi chú'.tr, type: 'multiline', initial: i?['note']),
    ]);
    if (r == null || !c.mounted) return;
    final ok = await run(c, () => i == null ? Api.I.post('/library', r) : Api.I.put('/library/${i['id']}', r), ok: 'Đã lưu'.tr);
    if (ok != null) setState(() => _k = UniqueKey());
  }
}
