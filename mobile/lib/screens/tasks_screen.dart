import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';
import 'bid_detail_screen.dart';

/// P02 Viec cua toi: "Dang den luot toi" va "Ke hoach cua toi" (CR-002)
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        Material(
          color: Colors.white,
          child: TabBar(tabs: [Tab(text: 'Đang đến lượt tôi'.tr), Tab(text: 'Kế hoạch của tôi'.tr)]),
        ),
        Expanded(
          child: AsyncView<dynamic>(
            load: () => Api.I.get('/tasks/my'),
            builder: (c, d, reload) => TabBarView(children: [_turn(c, d, reload), _plan(c, d, reload)]),
          ),
        ),
      ]),
    );
  }

  Widget _turn(BuildContext c, dynamic d, Future<void> Function() reload) {
    final items = List<Map<String, dynamic>>.from(d['turn']);
    if (items.isEmpty) return ListView(children: [EmptyView('Không có việc nào đang chờ bạn'.tr, icon: Icons.check_circle_outline)]);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final t = items[i];
        final b = Map<String, dynamic>.from(t['bid']);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${b['code']}', zone: t['zone'])));
              reload();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t['title']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${b['code']} · ${b['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.text2, fontSize: 13)),
                const SizedBox(height: 6),
                StageChip(b, compact: true),
                if (t['dueDate'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(trf('Hạn: {0}', [fmtDate(t['dueDate'])]), style: const TextStyle(fontSize: 12, color: AppColors.text2))),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _plan(BuildContext c, dynamic d, Future<void> Function() reload) {
    final items = List<Map<String, dynamic>>.from(d['plan']);
    final counts = Map<String, dynamic>.from(d['counts']);
    return ListView(padding: const EdgeInsets.only(bottom: 16), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Wrap(spacing: 8, runSpacing: 6, children: [
          Badge2(trf('{0} việc được giao', [counts['plan']]), tone: 'info'),
          Badge2(trf('{0} trễ', [counts['late']]), tone: 'danger'),
          Badge2(trf('{0} sắp hạn', [counts['soon']]), tone: 'warning'),
          Badge2(trf('{0} bị chặn', [counts['blocked']]), tone: ''),
        ]),
      ),
      if (items.isEmpty) EmptyView('Chưa có việc nào trong kế hoạch'.tr),
      for (final t in items) _taskTile(c, t, reload),
    ]);
  }
}

Map<String, List<String>> get taskStates => {
  'READY': ['Đến lượt'.tr, 'info'],
  'WAITING': ['Chờ việc trước'.tr, ''],
  'LATE': ['Trễ hạn'.tr, 'danger'],
  'LATE_WAITING': ['Trễ, chờ việc trước'.tr, 'danger'],
  'BLOCKED': ['Bị chặn'.tr, 'danger'],
  'DONE': ['Xong'.tr, 'success'],
  'SKIPPED': ['Bỏ qua'.tr, ''],
};

Widget _taskTile(BuildContext c, Map<String, dynamic> t, Future<void> Function() reload) {
  final st = taskStates[t['state']] ?? ['${t['state']}', ''];
  return ListTile(
    title: Text('${t['code']} · ${t['name']}'),
    subtitle: Text(trf('{0} · Hạn {1}{2}', [t['bidCode'], fmtDate(t['dueDate']), t['note'] != null ? '\n${t['note']}' : ''])),
    isThreeLine: t['note'] != null,
    trailing: Badge2(st[0], tone: st[1]),
    onTap: () async {
      await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${t['bidCode']}', zone: 'ke-hoach')));
      reload();
    },
  );
}
