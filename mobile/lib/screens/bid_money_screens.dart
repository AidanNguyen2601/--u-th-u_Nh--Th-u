import '../core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// Lap / sua bang gia du thau (khu Gia - nhay cam)
class PriceEditor extends StatefulWidget {
  final String code;
  final Map? price;
  const PriceEditor({super.key, required this.code, this.price});
  @override
  State<PriceEditor> createState() => _PriceEditorState();
}

class _Row {
  final name = TextEditingController();
  final unit = TextEditingController();
  final qty = TextEditingController();
  final unitPrice = TextEditingController();
  String group = 'A';
  num get amount => (num.tryParse(qty.text.replaceAll(',', '.')) ?? 0) * (num.tryParse(unitPrice.text.replaceAll('.', '').replaceAll(',', '')) ?? 0);
  Map<String, dynamic> toJson({bool withGroup = false}) => {
        if (withGroup) 'group': group,
        'name': name.text.trim(),
        'unit': unit.text.trim(),
        'qty': num.tryParse(qty.text.replaceAll(',', '.')) ?? 0,
        'unitPrice': num.tryParse(unitPrice.text.replaceAll('.', '').replaceAll(',', '')) ?? 0,
      };
}

class _PriceEditorState extends State<PriceEditor> {
  final List<_Row> _rows = [];

  @override
  void initState() {
    super.initState();
    for (final i in (widget.price?['items'] as List?) ?? const []) {
      final r = _Row();
      r.name.text = '${i['name'] ?? ''}';
      r.unit.text = '${i['unit'] ?? ''}';
      r.qty.text = '${i['qty'] ?? ''}';
      r.unitPrice.text = '${i['unitPrice'] ?? ''}';
      _rows.add(r);
    }
    if (_rows.isEmpty) _rows.add(_Row());
  }

  num get _total => _rows.fold<num>(0, (a, r) => a + r.amount);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(trf('Bảng giá · {0}', [widget.code]))),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        for (var i = 0; i < _rows.length; i++) _rowCard(i),
        TextButton.icon(onPressed: () => setState(() => _rows.add(_Row())), icon: const Icon(Icons.add), label: Text('Thêm hạng mục'.tr)),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: Text(trf('Tổng: {0}', [fmtMoney(_total)]), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            FilledButton(
              onPressed: () async {
                final r = await run(context, () => Api.I.put('/bids/${widget.code}/price', {'items': _rows.map((x) => x.toJson()).toList()}), ok: 'Đã lưu bảng giá'.tr);
                if (r != null && context.mounted) Navigator.pop(context, true);
              },
              child: Text('Lưu phiên bản mới'.tr),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _rowCard(int i) {
    final r = _rows[i];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            Expanded(child: TextField(controller: r.name, decoration: InputDecoration(labelText: 'Hạng mục'.tr))),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _rows.removeAt(i))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(width: 70, child: TextField(controller: r.unit, decoration: InputDecoration(labelText: 'ĐVT'.tr))),
            const SizedBox(width: 8),
            SizedBox(width: 80, child: TextField(controller: r.qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'SL'), onChanged: (_) => setState(() {}))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: r.unitPrice, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Đơn giá (đồng)'.tr), onChanged: (_) => setState(() {}))),
          ]),
          Align(alignment: Alignment.centerRight, child: Text(trf('Thành tiền: {0}', [fmtMoney(r.amount)]), style: const TextStyle(color: AppColors.text2))),
        ]),
      ),
    );
  }
}

/// Lap chi phi 8 nhom A-H -> hieu qua kinh doanh (noi bo)
class CostEditor extends StatefulWidget {
  final String code;
  final Map? hq;
  const CostEditor({super.key, required this.code, this.hq});
  @override
  State<CostEditor> createState() => _CostEditorState();
}

class _CostEditorState extends State<CostEditor> {
  final List<_Row> _rows = [];
  final _expl = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final i in (widget.hq?['rows'] as List?) ?? const []) {
      final r = _Row()..group = '${i['group'] ?? 'A'}';
      r.name.text = '${i['name'] ?? ''}';
      r.unit.text = '${i['unit'] ?? ''}';
      r.qty.text = '${i['qty'] ?? ''}';
      r.unitPrice.text = '${i['unitPrice'] ?? ''}';
      _rows.add(r);
    }
    _expl.text = '${widget.hq?['explanation'] ?? ''}';
  }

  @override
  Widget build(BuildContext context) {
    final groups = context.read<Session>().cat('COST');
    if (_rows.isEmpty) {
      for (final g in groups) {
        final r = _Row()..group = '${g['code']}';
        r.name.text = '${g['name']}';
        r.unit.text = 'gói'.tr;
        r.qty.text = '1';
        _rows.add(r);
      }
    }
    final price = (widget.hq?['calc']?['price'] as num?) ?? 0;
    final total = _rows.fold<num>(0, (a, r) => a + r.amount);
    final margin = price == 0 ? 0 : (price - total) * 100 / price;
    final min = (widget.hq?['threshold']?['min'] as num?) ?? 12;
    return Scaffold(
      appBar: AppBar(title: Text(trf('Hiệu quả kinh doanh · {0}', [widget.code]))),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              KV('Giá dùng để tính'.tr, '${fmtMoney(price)} (${widget.hq?['priceSource'] ?? ''})'),
              KV('Tổng chi phí'.tr, fmtMoney(total)),
              KV('Lợi nhuận'.tr, fmtMoney(price - total)),
              KV('Biên'.tr, null, child: Badge2(trf('{0}% (ngưỡng {1}%)', [margin.toStringAsFixed(1), min]), tone: margin >= min + 2 ? 'success' : margin >= min ? 'warning' : 'danger')),
            ]),
          ),
        ),
        for (var i = 0; i < _rows.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Row(children: [
                  DropdownButton<String>(
                    value: groups.any((g) => g['code'] == _rows[i].group) ? _rows[i].group : null,
                    items: [for (final g in groups) DropdownMenuItem(value: '${g['code']}', child: Text('${g['code']}'))],
                    onChanged: (v) => setState(() => _rows[i].group = v ?? 'A'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _rows[i].name, decoration: InputDecoration(labelText: 'Hạng mục chi phí'.tr))),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _rows.removeAt(i))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  SizedBox(width: 80, child: TextField(controller: _rows[i].qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Khối lượng'.tr), onChanged: (_) => setState(() {}))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _rows[i].unitPrice, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Đơn giá (đồng)'.tr), onChanged: (_) => setState(() {}))),
                ]),
              ]),
            ),
          ),
        TextButton.icon(onPressed: () => setState(() => _rows.add(_Row()..group = 'H')), icon: const Icon(Icons.add), label: Text('Thêm dòng chi phí'.tr)),
        TextField(controller: _expl, maxLines: 3, decoration: InputDecoration(labelText: 'Giải trình (bắt buộc khi biên dưới ngưỡng)'.tr)),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: () async {
              final r = await run(context, () => Api.I.put('/bids/${widget.code}/cost', {
                    'rows': _rows.map((x) => x.toJson(withGroup: true)).toList(),
                    'explanation': _expl.text.trim().isEmpty ? null : _expl.text.trim(),
                  }), ok: 'Đã lưu chi phí'.tr);
              if (r != null && context.mounted) Navigator.pop(context, true);
            },
            child: Text('Lưu chi phí'.tr),
          ),
        ),
      ),
    );
  }
}
