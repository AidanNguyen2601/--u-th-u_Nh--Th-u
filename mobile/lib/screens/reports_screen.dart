import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// P09 Bao cao: chi hien bao cao vai duoc xem; xuat Excel / PDF / CSV khi co quyen Xuat
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  static const icons = {
    'OVERVIEW': Icons.dashboard_outlined, 'BID_GRID': Icons.table_chart_outlined, 'WIN_RATE': Icons.emoji_events_outlined,
    'STAGE_TIME': Icons.timelapse, 'APPROVAL_TIME': Icons.how_to_reg_outlined, 'WORKLOAD': Icons.groups_outlined,
    'PRODUCTION_LOAD': Icons.factory_outlined, 'PR_STATUS': Icons.inventory_2_outlined, 'CAPABILITY_EXPIRY': Icons.verified_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      load: () => Api.I.get('/reports'),
      builder: (c, d, _) {
        final l = List<Map<String, dynamic>>.from(d);
        if (l.isEmpty) return ListView(children: const [EmptyView('Vai của bạn chưa được cấp báo cáo nào')]);
        return ListView(padding: const EdgeInsets.symmetric(vertical: 6), children: [
          for (final r in l)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                leading: Icon(icons[r['code']] ?? Icons.insert_chart_outlined, color: AppColors.primary),
                title: Text('${r['name']}'),
                subtitle: Text('${r['description'] ?? ''}'),
                trailing: Badge2(r['canExport'] == true ? 'Xem, xuất' : 'Chỉ xem', tone: r['canExport'] == true ? 'success' : ''),
                onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => ReportView(report: r))),
              ),
            ),
        ]);
      },
    );
  }
}

class ReportView extends StatefulWidget {
  final Map<String, dynamic> report;
  const ReportView({super.key, required this.report});
  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  final Map<String, String> _p = {};
  List<Map<String, dynamic>> _gridCols = [];
  Set<String> _selCols = {};
  Key _k = UniqueKey();

  String get code => '${widget.report['code']}';

  @override
  void initState() {
    super.initState();
    if (code == 'BID_GRID') {
      Api.I.get('/reports/BID_GRID/columns').then((r) => setState(() {
            _gridCols = List<Map<String, dynamic>>.from(r);
            _selCols = _gridCols.where((c) => c['default'] == true).map((c) => '${c['key']}').toSet();
          }));
    }
    if (code == 'WIN_RATE') _p['year'] = '${DateTime.now().year}';
  }

  Map<String, String> get _query => {..._p, if (code == 'BID_GRID' && _selCols.isNotEmpty) 'cols': _gridCols.where((c) => _selCols.contains(c['key'])).map((c) => c['key']).join(',')};

  @override
  Widget build(BuildContext context) {
    final canExport = widget.report['canExport'] == true;
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.report['name']}'),
        actions: [
          IconButton(icon: const Icon(Icons.filter_alt_outlined), tooltip: 'Lọc', onPressed: _filters),
          if (canExport)
            PopupMenuButton<String>(
              icon: const Icon(Icons.download),
              tooltip: 'Xuất báo cáo',
              onSelected: (f) => run(context, () => Api.I.openDownload('/reports/$code/export', {..._query, 'format': f})),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'xlsx', child: ListTile(leading: Icon(Icons.grid_on), title: Text('Excel (.xlsx)'))),
                PopupMenuItem(value: 'pdf', child: ListTile(leading: Icon(Icons.picture_as_pdf), title: Text('PDF'))),
                PopupMenuItem(value: 'csv', child: ListTile(leading: Icon(Icons.description), title: Text('CSV'))),
              ],
            ),
        ],
      ),
      body: AsyncView<dynamic>(
        key: _k,
        load: () => Api.I.get('/reports/$code', _query),
        builder: (c, d, _) => _render(Map<String, dynamic>.from(d)),
      ),
    );
  }

  Widget _render(Map<String, dynamic> r) {
    final kpis = List<Map<String, dynamic>>.from(r['kpis'] ?? const []);
    final sections = List<Map<String, dynamic>>.from(r['sections'] ?? const []);
    final notes = List<String>.from(r['notes'] ?? const []);
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (r['subtitle'] != null) Text('${r['subtitle']}', style: const TextStyle(color: AppColors.text2)),
      Text('Lập lúc ${fmtDateTime(r['generatedAt'])}', style: const TextStyle(color: AppColors.text2, fontSize: 12)),
      const SizedBox(height: 8),
      if (kpis.isNotEmpty)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in kpis)
            Container(
              width: 160,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${k['label']}', style: const TextStyle(fontSize: 12, color: AppColors.text2)),
                const SizedBox(height: 4),
                Text(k['type'] == 'money' ? fmtMoneyShort(k['value']) : fmtCell(k['value'], '${k['type']}'),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                if (k['hint'] != null) Text('${k['hint']}', style: const TextStyle(fontSize: 11, color: AppColors.text2)),
              ]),
            ),
        ]),
      for (final s in sections) ...[
        const SizedBox(height: 14),
        if (s['title'] != null) Text('${s['title']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.primary)),
        const SizedBox(height: 6),
        Card(child: _table(s)),
      ],
      for (final n in notes) Padding(padding: const EdgeInsets.only(top: 8), child: Text(n, style: const TextStyle(fontSize: 12, color: AppColors.text2))),
    ]);
  }

  Widget _table(Map<String, dynamic> s) {
    final cols = List<Map<String, dynamic>>.from(s['cols']);
    final rows = List<Map<String, dynamic>>.from(s['rows']);
    final totals = s['totals'] as Map?;
    final numeric = [for (final c in cols) ['num', 'money', 'pct'].contains(c['type'])];
    return SimpleTable(
      headers: [for (final c in cols) '${c['label']}'],
      numeric: numeric,
      rows: [
        for (final r in rows) [for (final c in cols) fmtCell(r[c['key']], '${c['type']}')],
        if (totals != null && totals.isNotEmpty)
          [for (var i = 0; i < cols.length; i++) totals.containsKey(cols[i]['key']) ? fmtCell(totals[cols[i]['key']], '${cols[i]['type']}') : (i == 0 ? 'Tổng' : '')],
      ],
    );
  }

  Future<void> _filters() async {
    final s = context.read<Session>();
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Bộ lọc', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          if (code == 'WIN_RATE')
            DropdownButtonFormField<String>(
              initialValue: _p['year'],
              decoration: const InputDecoration(labelText: 'Năm'),
              items: [for (var y = DateTime.now().year; y >= DateTime.now().year - 4; y--) DropdownMenuItem(value: '$y', child: Text('$y'))],
              onChanged: (v) => set(() => _p['year'] = v ?? ''),
            ),
          if (code == 'CAPABILITY_EXPIRY')
            TextFormField(initialValue: _p['days'] ?? '60', decoration: const InputDecoration(labelText: 'Trong số ngày tới'), keyboardType: TextInputType.number, onChanged: (v) => _p['days'] = v),
          if (code != 'CAPABILITY_EXPIRY') ...[
            for (final t in const [['region', 'REGION', 'Vùng nuôi'], ['investor', 'INVESTOR', 'Chủ đầu tư'], ['method', 'METHOD', 'Hình thức']])
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: DropdownButtonFormField<String>(
                  initialValue: _p[t[0]] ?? '',
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t[2]),
                  items: [const DropdownMenuItem(value: '', child: Text('Tất cả')), for (final i in s.cat(t[1])) DropdownMenuItem(value: '${i['code']}', child: Text('${i['name']}'))],
                  onChanged: (v) => set(() => _p[t[0]] = v ?? ''),
                ),
              ),
          ],
          if (code == 'BID_GRID' && _gridCols.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Cột hiển thị', style: TextStyle(fontWeight: FontWeight.w700)),
            const Text('Cột giá, hiệu quả chỉ có khi vai được cấp quyền', style: TextStyle(fontSize: 12, color: AppColors.text2)),
            Wrap(spacing: 6, children: [
              for (final col in _gridCols)
                FilterChip(
                  label: Text('${col['label']}'),
                  selected: _selCols.contains(col['key']),
                  onSelected: (v) => set(() => v ? _selCols.add('${col['key']}') : _selCols.remove(col['key'])),
                ),
            ]),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Áp dụng')),
        ]),
      ),
    );
    if (res == true) setState(() => _k = UniqueKey());
  }
}
