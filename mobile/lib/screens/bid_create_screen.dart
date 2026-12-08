import '../core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// P04 Tao goi thau 3 buoc: thong tin -> phan cong va ke hoach (viec sinh san theo SLA) -> xac nhan
class BidCreateScreen extends StatefulWidget {
  const BidCreateScreen({super.key});
  @override
  State<BidCreateScreen> createState() => _BidCreateScreenState();
}

class _BidCreateScreenState extends State<BidCreateScreen> {
  int _step = 0;
  final _name = TextEditingController();
  final _qty = TextEditingController();
  final _value = TextEditingController();
  String? _product, _investor, _method, _region;
  int? _owner;
  DateTime? _deadline;
  List<Map<String, dynamic>> _owners = [];
  List<Map<String, dynamic>> _plan = [];
  final Map<String, Map<String, dynamic>> _ov = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.I.get('/lookup/users', {'role': 'nv'}).then((r) => setState(() => _owners = List<Map<String, dynamic>>.from(r))).catchError((_) {});
  }

  bool get _infoOk => _name.text.trim().isNotEmpty && _deadline != null && _product != null && _investor != null && _method != null && _region != null;

  Future<void> _toPlan() async {
    if (!_infoOk) {
      toast(context, 'Điền đủ tên, cấu hình, chủ đầu tư, hình thức, vùng nuôi và hạn nộp'.tr, error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await run(context, () => Api.I.get('/bids/plan-preview', {'deadline': isoDate(_deadline!), 'ownerId': _owner}));
    setState(() => _busy = false);
    if (r != null) {
      setState(() {
        _plan = List<Map<String, dynamic>>.from(r);
        _step = 1;
      });
    }
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    final r = await run(context, () => Api.I.post('/bids', {
          'name': _name.text.trim(),
          'productCode': _product,
          'quantity': int.tryParse(_qty.text),
          'investorCode': _investor,
          'methodCode': _method,
          'regionCode': _region,
          'estValue': num.tryParse(_value.text.replaceAll('.', '').replaceAll(',', '')),
          'submitDeadline': isoDate(_deadline!),
          'ownerId': _owner,
          'plan': _ov,
        }), ok: 'Đã tạo gói thầu'.tr);
    setState(() => _busy = false);
    if (r != null && mounted) Navigator.pop(context, '${r['code']}');
  }

  Widget _dd(String label, String type, String? value, ValueChanged<String?> on) {
    final s = context.read<Session>();
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [for (final i in s.cat(type)) DropdownMenuItem(value: '${i['code']}', child: Text('${i['name']}', overflow: TextOverflow.ellipsis))],
      onChanged: on,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Scaffold(
      appBar: AppBar(title: Text(trf('Tạo gói thầu · Bước {0}/3', [_step + 1]))),
      body: [_info(s), _planView(), _confirm(s)][_step],
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            if (_step > 0) OutlinedButton(onPressed: () => setState(() => _step--), child: Text('Quay lại'.tr)),
            const Spacer(),
            FilledButton(
              onPressed: _busy ? null : [_toPlan, () => setState(() => _step = 2), _create][_step],
              child: Text(['Tiếp: Phân công và kế hoạch'.tr, 'Tiếp: Xác nhận'.tr, 'Tạo gói'.tr][_step]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _info(Session s) => ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: InputDecoration(labelText: 'Tên gói thầu *'.tr), maxLines: 2, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        _dd('Cấu hình sản phẩm *'.tr, 'PRODUCT', _product, (v) => setState(() => _product = v)),
        const SizedBox(height: 12),
        TextField(controller: _qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Số lượng'.tr)),
        const SizedBox(height: 12),
        _dd('Chủ đầu tư *'.tr, 'INVESTOR', _investor, (v) => setState(() => _investor = v)),
        const SizedBox(height: 12),
        _dd('Hình thức lựa chọn nhà thầu *'.tr, 'METHOD', _method, (v) => setState(() => _method = v)),
        const SizedBox(height: 12),
        _dd('Vùng nuôi *'.tr, 'REGION', _region, (v) => setState(() => _region = v)),
        const SizedBox(height: 12),
        if (s.canView('gdt3-gia'))
          TextField(controller: _value, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Giá trị dự kiến (đồng)'.tr)),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Hạn nộp thầu *'.tr),
          subtitle: Text(_deadline == null ? 'Chưa chọn'.tr : fmtDate(_deadline!.toIso8601String())),
          trailing: const Icon(Icons.event),
          onTap: () async {
            final d = await showDatePicker(context: context, firstDate: DateTime.now().add(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)),
                initialDate: _deadline ?? DateTime.now().add(const Duration(days: 30)));
            if (d != null) setState(() => _deadline = d);
          },
        ),
        if (s.roleCode == 'tb')
          DropdownButtonFormField<int>(
            initialValue: _owner,
            decoration: InputDecoration(labelText: 'Người phụ trách (NV Ban đấu thầu)'.tr),
            items: [for (final u in _owners) DropdownMenuItem(value: (u['id'] as num).toInt(), child: Text('${u['fullName']}'))],
            onChanged: (v) => setState(() => _owner = v),
          ),
      ]);

  Widget _planView() {
    final head = _plan.isEmpty ? <String, dynamic>{} : _plan.first;
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final t in _plan) {
      groups.putIfAbsent((t['stage'] as num).toInt(), () => []).add(t);
    }
    final names = {0: 'GĐT0 · Khởi tạo, phân công'.tr, 1: 'GĐT1 · Tiếp nhận HSMT'.tr, 2: 'GĐT2 · Bóc tách'.tr, 3: 'GĐT3 · Lập HSDT'.tr, 4: 'GĐT4 · Duyệt và nộp'.tr, 9: 'Mua hàng PR'.tr};
    return ListView(padding: const EdgeInsets.only(bottom: 12), children: [
      if (head['_budgetDays'] != null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Badge2(trf('Quỹ {0} ngày đến hạn nộp · cần {1} ngày theo hạn chuẩn', [head['_budgetDays'], head['_needDays']]),
              tone: (head['_budgetDays'] as num) >= (head['_needDays'] as num) ? 'success' : 'danger'),
        ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text('Việc sinh sẵn theo hạn chuẩn, tính lùi từ hạn nộp. Bỏ chọn việc không cần (trừ việc bắt buộc).'.tr, style: TextStyle(color: AppColors.text2)),
      ),
      for (final e in groups.entries) ...[
        Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 4), child: Text(names[e.key] ?? '${e.key}', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
        for (final t in e.value)
          CheckboxListTile(
            dense: true,
            value: _ov[t['code']]?['skip'] != true,
            onChanged: t['required'] == true ? null : (v) => setState(() => _ov['${t['code']}'] = {...?_ov[t['code']], 'skip': v == false}),
            title: Text('${t['code']} · ${t['name']}'),
            subtitle: Text(trf('{0} · {1} · Hạn {2}{3}', [roleNames[t['roleCode']] ?? t['roleCode'], t['assigneeName'] ?? 'chưa có người', fmtDate(t['dueDate']), t['required'] == true ? ' · bắt buộc' : ''])),
          ),
      ],
    ]);
  }

  Widget _confirm(Session s) {
    final skipped = _ov.values.where((v) => v['skip'] == true).length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      KV('Tên gói'.tr, _name.text),
      KV('Cấu hình'.tr, s.catName('PRODUCT', _product)),
      KV('Số lượng'.tr, _qty.text),
      KV('Chủ đầu tư'.tr, s.catName('INVESTOR', _investor)),
      KV('Hình thức'.tr, s.catName('METHOD', _method)),
      KV('Vùng nuôi'.tr, s.catName('REGION', _region)),
      if (s.canView('gdt3-gia')) KV('Giá trị dự kiến'.tr, _value.text.isEmpty ? '—' : fmtMoney(num.tryParse(_value.text))),
      KV('Hạn nộp'.tr, fmtDate(_deadline?.toIso8601String())),
      KV('Kế hoạch'.tr, trf('{0} việc ({1} việc bỏ qua)', [_plan.length - skipped, skipped])),
      const SizedBox(height: 12),
      Text(s.roleCode == 'tb' ? 'Bạn là Trưởng ban: phân công được xác nhận ngay khi tạo.'.tr : 'Trưởng Ban đấu thầu sẽ nhận việc "Xác nhận phân công và kế hoạch".'.tr,
          style: const TextStyle(color: AppColors.text2)),
    ]);
  }
}
