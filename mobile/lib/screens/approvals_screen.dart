import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';
import 'bid_detail_screen.dart';

/// P06 Phe duyet: Cho toi duyet / Da xu ly. Duyet nhanh co the hieu qua kinh doanh mo trong ho so.
class ApprovalsScreen extends StatelessWidget {
  const ApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        Material(color: Colors.white, child: TabBar(tabs: [Tab(text: 'Chờ tôi duyệt'.tr), Tab(text: 'Đã xử lý'.tr)])),
        Expanded(
          child: AsyncView<dynamic>(
            load: () => Api.I.get('/approvals'),
            builder: (c, d, reload) {
              final waiting = List<Map<String, dynamic>>.from(d['waiting']);
              final handled = List<Map<String, dynamic>>.from(d['handled']);
              return TabBarView(children: [
                waiting.isEmpty
                    ? ListView(children: [EmptyView('Không có hồ sơ nào chờ bạn duyệt'.tr, icon: Icons.task_alt)])
                    : ListView(children: [for (final w in waiting) _waitCard(c, w, reload)]),
                handled.isEmpty
                    ? ListView(children: [EmptyView('Chưa xử lý hồ sơ nào'.tr)])
                    : ListView(children: [
                        for (final h in handled)
                          ListTile(
                            leading: Icon(h['status'] == 'APPROVED' ? Icons.check_circle : Icons.undo, color: h['status'] == 'APPROVED' ? AppColors.success : AppColors.danger),
                            title: Text(trf('{0} · Cấp {1}', [h['bidCode'], h['level']])),
                            subtitle: Text('${h['bidName']}\n${fmtDateTime(h['actedAt'])}${h['comment'] != null ? ' · ${h['comment']}' : ''}'),
                            isThreeLine: true,
                            onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${h['bidCode']}', zone: 'gdt4'))),
                          ),
                      ]),
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _waitCard(BuildContext c, Map<String, dynamic> w, Future<void> Function() reload) {
    final b = Map<String, dynamic>.from(w['bid']);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${b['code']}', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
            const SizedBox(width: 8),
            Badge2(trf('Cấp {0} · vòng {1}', [w['level'], w['round']]), tone: 'warning'),
            const Spacer(),
            if (b['estValue'] != null) Text(fmtMoneyShort(b['estValue']), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text('${b['name']}'),
          Text(trf('{0} · Nộp {1} · chờ từ {2}', [b['investor'], fmtDate(b['submitDeadline']), fmtDate(w['since'])]), style: const TextStyle(fontSize: 12, color: AppColors.text2)),
          const SizedBox(height: 6),
          StageChip(b, compact: true),
          const SizedBox(height: 8),
          Row(children: [
            TextButton(
              onPressed: () async {
                await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${b['code']}', zone: 'gdt3-hq')));
                reload();
              },
              child: Text('Xem hồ sơ, hiệu quả'.tr),
            ),
            const Spacer(),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: () async {
                final t = await promptText(c, trf('Trả lại hồ sơ {0}', [b['code']]), label: 'Ý kiến (bắt buộc)'.tr, required: true);
                if (t == null || !c.mounted) return;
                final r = await run(c, () => Api.I.post('/approvals/${w['approvalId']}/return', {'comment': t}), ok: 'Đã trả lại'.tr);
                if (r != null) reload();
              },
              child: Text('Trả lại'.tr),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final t = await promptText(c, trf('Duyệt cấp {0} · {1}', [w['level'], b['code']]), label: 'Ý kiến (không bắt buộc)'.tr);
                if (t == null || !c.mounted) return;
                final r = await run(c, () => Api.I.post('/approvals/${w['approvalId']}/approve', {'comment': t.isEmpty ? null : t}), ok: 'Đã duyệt'.tr);
                if (r != null) reload();
              },
              child: Text('Duyệt'.tr),
            ),
          ]),
        ]),
      ),
    );
  }
}
