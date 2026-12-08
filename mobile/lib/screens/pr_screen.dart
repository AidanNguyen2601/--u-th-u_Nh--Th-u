import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// P07 Mua hang PR: danh sach, lap PR tu BOM da chot, xuat tep nhap Oracle Fusion, cap nhat trang thai Oracle
class PrScreen extends StatefulWidget {
  const PrScreen({super.key});
  @override
  State<PrScreen> createState() => _PrScreenState();
}

class _PrScreenState extends State<PrScreen> {
  String _status = '';
  final Set<int> _sel = {};
  Key _k = UniqueKey();

  static const tones = {'NHAP': '', 'DA_GUI': 'info', 'DA_DUYET': 'success', 'LOI': 'danger', 'TU_CHOI': 'danger'};

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      key: _k,
      load: () => Api.I.get('/pr', {'status': _status}),
      builder: (c, d, reload) {
        final items = List<Map<String, dynamic>>.from(d['items']);
        final counts = Map<String, dynamic>.from(d['counts']);
        final statuses = Map<String, dynamic>.from(d['statuses']);
        final canEdit = d['canEdit'] == true;
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: canEdit
              ? FloatingActionButton.extended(onPressed: () => _create(c), icon: const Icon(Icons.add), label: const Text('Lập PR'))
              : null,
          body: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                ChoiceChip(label: const Text('Tất cả'), selected: _status.isEmpty, onSelected: (_) => setState(() { _status = ''; _k = UniqueKey(); })),
                for (final e in statuses.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text('${e.value}${counts[e.key] != null ? ' (${counts[e.key]})' : ''}'),
                      selected: _status == e.key,
                      onSelected: (_) => setState(() { _status = e.key; _k = UniqueKey(); }),
                    ),
                  ),
              ]),
            ),
            if (canEdit && _sel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FilledButton.icon(
                  icon: const Icon(Icons.file_download),
                  label: Text('Xuất tệp Oracle cho ${_sel.length} PR'),
                  onPressed: () async {
                    await run(c, () => Api.I.openDownload('/pr/export', {'ids': _sel.join(',')}));
                    setState(() { _sel.clear(); _k = UniqueKey(); });
                  },
                ),
              ),
            if (items.isEmpty) const EmptyView('Không có PR'),
            for (final p in items)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: canEdit && ['NHAP', 'LOI', 'TU_CHOI'].contains(p['status'])
                      ? Checkbox(value: _sel.contains(p['id']), onChanged: (v) => setState(() => v == true ? _sel.add((p['id'] as num).toInt()) : _sel.remove(p['id'])))
                      : const Icon(Icons.inventory_2_outlined),
                  title: Text('${p['code']} · ${p['name']}'),
                  subtitle: Text('${p['bidCode'] ?? ''} · ${p['lineCount']} dòng · cần ${fmtDate(p['needBy'])}'
                      '${p['priceRestricted'] == true ? '' : ' · ${fmtMoney(p['total'])}'}${p['errorMsg'] != null ? '\n${p['errorMsg']}' : ''}'),
                  isThreeLine: p['errorMsg'] != null,
                  trailing: Badge2('${p['statusLabel']}', tone: tones[p['status']]),
                  onTap: () => _detail(c, (p['id'] as num).toInt(), canEdit),
                ),
              ),
          ]),
        );
      },
    );
  }

  Future<void> _create(BuildContext c) async {
    final bids = List<Map<String, dynamic>>.from(await Api.I.get('/bids', {'active': 'true'}));
    final ok = bids.where((b) => (b['stage'] as num) >= 3).toList();
    if (!c.mounted) return;
    final r = await showForm(c, 'Lập PR từ BOM đã chốt', [
      F('bidId', 'Gói thầu', type: 'select', required: true, options: [for (final b in ok) MapEntry('${b['id']}', '${b['code']} · ${b['name']}')]),
      const F('name', 'Tên PR'),
      const F('needBy', 'Ngày cần hàng', type: 'date'),
    ], intro: 'Dòng vật tư lấy từ BOM thẻ R&D đã chốt.');
    if (r == null || !c.mounted) return;
    final res = await run(c, () => Api.I.post('/pr', {...r, 'fromBom': true}), ok: 'Đã lập PR');
    if (res != null) setState(() => _k = UniqueKey());
  }

  Future<void> _detail(BuildContext c, int id, bool canEdit) async {
    final p = await run(c, () => Api.I.get('/pr/$id'));
    if (p == null || !c.mounted) return;
    await showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (s) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (_, ctl) => ListView(controller: ctl, padding: const EdgeInsets.all(16), children: [
          Text('${p['code']} · ${p['name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          KV('Gói', '${p['bidCode'] ?? '—'}'),
          KV('Trạng thái', '${p['statusLabel']}'),
          KV('Mã Oracle', '${p['oracleRef'] ?? '—'}'),
          if (p['errorMsg'] != null) KV('Lỗi', '${p['errorMsg']}'),
          KV('Tổng', p['priceRestricted'] == true ? null : fmtMoney(p['total']), child: p['priceRestricted'] == true ? const Restricted() : null),
          const SizedBox(height: 8),
          SimpleTable(
            headers: const ['#', 'Mã', 'Mô tả', 'ĐVT', 'SL', 'Đơn giá'],
            numeric: const [true, false, false, false, true, true],
            rows: [for (final l in p['lines'] as List) ['${l['lineNo']}', '${l['itemCode'] ?? ''}', '${l['description']}', '${l['uom'] ?? ''}', fmtNum(l['quantity']), l['unitPrice'] == null ? '—' : fmtNum(l['unitPrice'])]],
          ),
          if (canEdit && p['status'] == 'DA_GUI') ...[
            const SizedBox(height: 12),
            const Text('Cập nhật phản hồi từ Oracle', style: TextStyle(fontWeight: FontWeight.w700)),
            Wrap(spacing: 8, children: [
              FilledButton(onPressed: () => _setStatus(s, id, 'DA_DUYET'), child: const Text('Đã duyệt')),
              OutlinedButton(onPressed: () => _setStatus(s, id, 'LOI'), child: const Text('Lỗi gửi')),
              OutlinedButton(onPressed: () => _setStatus(s, id, 'TU_CHOI'), child: const Text('Bị từ chối')),
            ]),
          ],
        ]),
      ),
    );
    setState(() => _k = UniqueKey());
  }

  Future<void> _setStatus(BuildContext c, int id, String st) async {
    final r = await showForm(c, 'Cập nhật trạng thái Oracle', [
      if (st == 'DA_DUYET') const F('oracleRef', 'Mã yêu cầu trên Oracle') else const F('errorMsg', 'Thông báo lỗi', required: true, type: 'multiline'),
    ]);
    if (r == null || !c.mounted) return;
    final ok = await run(c, () => Api.I.post('/pr/$id/status', {'status': st, ...r}), ok: 'Đã cập nhật');
    if (ok != null && c.mounted) Navigator.pop(c);
  }
}
