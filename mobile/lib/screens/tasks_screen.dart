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
        const Material(
          color: Colors.white,
          child: TabBar(tabs: [Tab(text: 'Đang đến lượt tôi'), Tab(text: 'Kế hoạch của tôi')]),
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
    if (items.isEmpty) return ListView(children: const [EmptyView('Không có việc nào đang chờ bạn', icon: Icons.check_circle_outline)]);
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
                if (t['dueDate'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Hạn: ${fmtDate(t['dueDate'])}', style: const TextStyle(fontSize: 12, color: AppColors.text2))),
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
          Badge2('${counts['plan']} việc được giao', tone: 'info'),
          Badge2('${counts['late']} trễ', tone: 'danger'),
          Badge2('${counts['soon']} sắp hạn', tone: 'warning'),
          Badge2('${counts['blocked']} bị chặn', tone: ''),
        ]),
      ),
      if (items.isEmpty) const EmptyView('Chưa có việc nào trong kế hoạch'),
      for (final t in items) _taskTile(c, t, reload),
    ]);
  }
}

const taskStates = {
  'READY': ['Đến lượt', 'info'],
  'WAITING': ['Chờ việc trước', ''],
  'LATE': ['Trễ hạn', 'danger'],
  'LATE_WAITING': ['Trễ, chờ việc trước', 'danger'],
  'BLOCKED': ['Bị chặn', 'danger'],
  'DONE': ['Xong', 'success'],
  'SKIPPED': ['Bỏ qua', ''],
};

Widget _taskTile(BuildContext c, Map<String, dynamic> t, Future<void> Function() reload) {
  final st = taskStates[t['state']] ?? ['${t['state']}', ''];
  return ListTile(
    title: Text('${t['code']} · ${t['name']}'),
    subtitle: Text('${t['bidCode']} · Hạn ${fmtDate(t['dueDate'])}${t['note'] != null ? '\n${t['note']}' : ''}'),
    isThreeLine: t['note'] != null,
    trailing: Badge2(st[0], tone: st[1]),
    onTap: () async {
      await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${t['bidCode']}', zone: 'ke-hoach')));
      reload();
    },
  );
}
