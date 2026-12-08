import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import 'bid_create_screen.dart';
import 'bid_detail_screen.dart';

/// P03 Goi thau: dang Danh sach / Pipeline (cot GĐT1-5 + Ket thuc)
class BidsScreen extends StatefulWidget {
  const BidsScreen({super.key});
  @override
  State<BidsScreen> createState() => _BidsScreenState();
}

class _BidsScreenState extends State<BidsScreen> {
  bool _pipeline = false;
  String _stage = '';
  String _flag = '';
  bool _mine = false;
  bool _active = true;
  Key _k = UniqueKey();

  void _reload() => setState(() => _k = UniqueKey());

  @override
  void initState() {
    super.initState();
    final role = context.read<Session>().roleCode;
    _pipeline = role == 'tb' || role == 'gd' || role == 'ct';   // R05: mac dinh cua Truong BDT va Giam doc
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: s.canCreateBid
          ? FloatingActionButton.extended(
              onPressed: () async {
                final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BidCreateScreen()));
                if (code != null && context.mounted) {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => BidDetailScreen(code: code)));
                }
                _reload();
              },
              icon: const Icon(Icons.add),
              label: const Text('Tạo gói'),
            )
          : null,
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.view_list), label: Text('Danh sách')),
                  ButtonSegment(value: true, icon: Icon(Icons.view_column), label: Text('Pipeline')),
                ],
                selected: {_pipeline},
                onSelectionChanged: (v) => setState(() => _pipeline = v.first),
              ),
              const SizedBox(width: 8),
              if (!_pipeline) ...[
                DropdownButton<String>(
                  value: _stage,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Mọi giai đoạn')),
                    DropdownMenuItem(value: '1', child: Text('GĐT1 · Tiếp nhận')),
                    DropdownMenuItem(value: '2', child: Text('GĐT2 · Bóc tách')),
                    DropdownMenuItem(value: '3', child: Text('GĐT3 · Lập HSDT')),
                    DropdownMenuItem(value: '4', child: Text('GĐT4 · Duyệt, nộp')),
                    DropdownMenuItem(value: '5', child: Text('GĐT5 · Sau thầu')),
                  ],
                  onChanged: (v) => setState(() {
                    _stage = v ?? '';
                    _k = UniqueKey();
                  }),
                ),
                const SizedBox(width: 6),
                for (final f in const [['late', 'Quá hạn'], ['soon', 'Sắp hạn']])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(f[1]),
                      selected: _flag == f[0],
                      onSelected: (v) => setState(() {
                        _flag = v ? f[0] : '';
                        _k = UniqueKey();
                      }),
                    ),
                  ),
                FilterChip(label: const Text('Của tôi'), selected: _mine, onSelected: (v) => setState(() {
                  _mine = v;
                  _k = UniqueKey();
                })),
                const SizedBox(width: 6),
                FilterChip(label: const Text('Đang xử lý'), selected: _active, onSelected: (v) => setState(() {
                  _active = v;
                  _k = UniqueKey();
                })),
              ],
            ]),
          ),
        ),
        Expanded(
          child: _pipeline
              ? AsyncView<dynamic>(key: ValueKey('p$_k'), load: () => Api.I.get('/bids/pipeline'), builder: (c, d, r) => _pipe(c, d, r))
              : AsyncView<dynamic>(
                  key: ValueKey('l$_k'),
                  load: () => Api.I.get('/bids', {'stage': _stage, 'flag': _flag, 'mine': _mine ? 'true' : null, 'active': _active ? 'true' : null}),
                  builder: (c, d, r) => _list(c, List<Map<String, dynamic>>.from(d), r),
                ),
        ),
      ]),
    );
  }

  Widget _list(BuildContext c, List<Map<String, dynamic>> l, Future<void> Function() reload) {
    if (l.isEmpty) return ListView(children: const [EmptyView('Không có gói nào khớp bộ lọc trong vùng dữ liệu của bạn')]);
    return ListView.builder(
      padding: const EdgeInsets.only(top: 6, bottom: 80),
      itemCount: l.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) return Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 4), child: Text('${l.length} gói', style: const TextStyle(color: AppColors.text2)));
        return BidCard(l[i - 1], onTap: () async {
          await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${l[i - 1]['code']}')));
          reload();
        });
      },
    );
  }

  Widget _pipe(BuildContext c, dynamic d, Future<void> Function() reload) {
    final cols = List<Map<String, dynamic>>.from(d);
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8),
      children: [
        for (final col in cols)
          Container(
            width: 290,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(color: const Color(0xFFE8EDF3), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  Expanded(child: Text('${col['key'] == 'END' ? '' : '${col['key']} · '}${col['name']}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
                  Badge2('${(col['items'] as List).length}', tone: 'info'),
                ]),
              ),
              Expanded(
                child: ListView(children: [
                  for (final b in List<Map<String, dynamic>>.from(col['items']))
                    BidCard(b, dense: true, onTap: () async {
                      await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${b['code']}')));
                      reload();
                    }),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

class BidCard extends StatelessWidget {
  final Map<String, dynamic> b;
  final VoidCallback onTap;
  final bool dense;
  const BidCard(this.b, {super.key, required this.onTap, this.dense = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.symmetric(horizontal: dense ? 6 : 12, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('${b['code']}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
              const Spacer(),
              if (b['estValue'] != null) Text(fmtMoneyShort(b['estValue']), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 2),
            Text('${b['name']}', maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text('${b['investor'] ?? ''} · Nộp ${fmtDate(b['submitDeadline'])} · ${b['owner'] ?? ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.text2)),
            const SizedBox(height: 6),
            StageChip(b, compact: dense),
          ]),
        ),
      ),
    );
  }
}
