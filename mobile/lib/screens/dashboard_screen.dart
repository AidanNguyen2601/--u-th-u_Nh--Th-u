import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';
import 'bid_detail_screen.dart';

/// Tong quan (dashboard): chi so chinh, bieu do theo giai doan / thang / chu dau tu, han nop sap toi, ket qua gan day.
/// So lieu theo vung du lieu cua nguoi xem; so tien chi hien khi co quyen khu Gia.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      load: () => Api.I.get('/dashboard'),
      builder: (c, d, reload) {
        final m = Map<String, dynamic>.from(d);
        final k = Map<String, dynamic>.from(m['kpis']);
        final money = m['money'] == true;
        return LayoutBuilder(builder: (c, cons) {
          final wide = cons.maxWidth >= 900;
          Widget pair(Widget a, Widget b) => wide
              ? IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]))
              : Column(children: [a, const SizedBox(height: 12), b]);
          return ListView(padding: const EdgeInsets.all(12), children: [
            Text(trf('Phạm vi dữ liệu: {0}', [m['scope']]), style: const TextStyle(fontSize: 12, color: AppColors.text2)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              _Tile('Gói đang xử lý'.tr, '${k['active']}', Icons.folder_copy_outlined),
              _Tile('Quá hạn giai đoạn'.tr, '${k['late']}', Icons.error_outline, hint: trf('Sắp hạn: {0}', [k['soon']]), alert: (k['late'] ?? 0) > 0),
              _Tile('Hạn nộp 7 ngày tới'.tr, '${k['dueWeek']}', Icons.event_outlined),
              _Tile('Việc của tôi'.tr, '${k['myTasks']}', Icons.inbox_outlined, hint: trf('Trễ: {0}', [k['myLate']]), alert: (k['myLate'] ?? 0) > 0),
              _Tile('Chờ tôi duyệt'.tr, '${k['pendingApprovals']}', Icons.task_alt),
              _Tile(trf('Tỷ lệ trúng {0}', [k['year']]), k['winRate'] == null ? '—' : '${k['winRate']}%', Icons.emoji_events_outlined,
                  hint: trf('Trúng {0}/{1} gói có kết quả', [k['won'], k['decided']])),
              if (money) _Tile('Giá trị đang dự thầu'.tr, fmtMoneyShort(k['pipeline']), Icons.payments_outlined),
              if (money) _Tile(trf('Giá trị trúng {0}', [k['year']]), fmtMoneyShort(k['wonValue']), Icons.workspace_premium_outlined),
            ]),
            const SizedBox(height: 12),
            pair(
              _Panel('Gói đang xử lý theo giai đoạn'.tr, _StageBars(List<Map<String, dynamic>>.from(m['byStage']))),
              _Panel('Kết quả 12 tháng gần nhất'.tr, _MonthlyBars(List<Map<String, dynamic>>.from(m['monthly']))),
            ),
            const SizedBox(height: 12),
            pair(
              _Panel('Chủ đầu tư nhiều gói nhất'.tr, _InvestorBars(List<Map<String, dynamic>>.from(m['byInvestor']))),
              _Panel('Sắp đến hạn nộp (30 ngày)'.tr, _Upcoming(List<Map<String, dynamic>>.from(m['upcoming']))),
            ),
            const SizedBox(height: 12),
            _Panel('Kết quả gần đây'.tr, _Recent(List<Map<String, dynamic>>.from(m['recent']), money)),
          ]);
        });
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final String? hint;
  final bool alert;
  const _Tile(this.label, this.value, this.icon, {this.hint, this.alert = false});
  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: alert ? AppColors.danger : AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.text2)),
              const SizedBox(height: 2),
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
              if (hint != null)
                Row(children: [
                  if (alert) const Padding(padding: EdgeInsets.only(right: 3), child: Icon(Icons.warning_amber, size: 12, color: AppColors.danger)),
                  Flexible(child: Text(hint!, style: TextStyle(fontSize: 11, color: alert ? AppColors.danger : AppColors.text2))),
                ]),
            ]),
          ),
        ]),
      );
}

class _Panel extends StatelessWidget {
  final String title;
  final Widget child;
  const _Panel(this.title, this.child);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.navy)),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

/// Thanh ngang 1 chuoi: nhan ben trai, thanh, gia tri ben phai; re chuot hien chi tiet
class _HBar extends StatelessWidget {
  final String label, valueText, tip;
  final double frac;
  final Color color;
  const _HBar(this.label, this.frac, this.valueText, this.tip, {required this.color});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 150, child: Text(label, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 14,
                    width: frac <= 0 ? 0 : (c.maxWidth * frac).clamp(3, c.maxWidth),
                    decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4))),
                  ),
                ),
              ),
            ),
            SizedBox(width: 44, child: Text(valueText, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          ]),
        ),
      );
}

class _StageBars extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const _StageBars(this.rows);
  @override
  Widget build(BuildContext context) {
    final max = rows.fold<num>(0, (a, r) => _n(r['count']) > a ? _n(r['count']) : a);
    return Column(children: [
      for (final r in rows)
        _HBar(stageLabel(r['stage'], '${r['name']}'), max == 0 ? 0 : _n(r['count']) / max, '${r['count']}',
            trf('{0}: {1} gói\nQuá hạn {2} · Sắp hạn {3}', [stageLabel(r['stage'], '${r['name']}'), r['count'], r['late'], r['soon']]),
            color: AppColors.primary),
      const SizedBox(height: 6),
      Text('Rê chuột vào thanh để xem số gói quá hạn / sắp hạn.'.tr, style: const TextStyle(fontSize: 11, color: AppColors.text2)),
    ]);
  }
}

/// Cot nhom theo thang: Trung (mau chinh) va Khong trung (xam), co chu thich
class _MonthlyBars extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const _MonthlyBars(this.rows);
  static const _lost = Color(0xFF9AA8BA);
  @override
  Widget build(BuildContext context) {
    final max = rows.fold<num>(0, (a, r) => [a, _n(r['won']), _n(r['lost'])].reduce((x, y) => x > y ? x : y));
    const h = 140.0;
    Widget bar(num v, Color c) => Container(
          width: 9,
          height: max == 0 || v == 0 ? 0 : (h * v / max).clamp(3, h).toDouble(),
          decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _legend(AppColors.primary, 'Trúng'.tr),
        const SizedBox(width: 14),
        _legend(_lost, 'Không trúng'.tr),
      ]),
      const SizedBox(height: 10),
      SizedBox(
        height: h + 22,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final r in rows)
            Expanded(
              child: Tooltip(
                message: trf('Tháng {0}\nTrúng {1} · Không trúng {2}\nGói mới tiếp nhận {3}', [r['month'], r['won'], r['lost'], r['created']]),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    bar(_n(r['won']), AppColors.primary),
                    const SizedBox(width: 2),
                    bar(_n(r['lost']), _lost),
                  ]),
                  Container(height: 1, color: AppColors.border),
                  const SizedBox(height: 4),
                  Text('${r['month']}'.substring(0, 2), style: const TextStyle(fontSize: 10, color: AppColors.text2)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }

  static Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 5),
        Text(t, style: const TextStyle(fontSize: 12, color: AppColors.text2)),
      ]);
}

class _InvestorBars extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const _InvestorBars(this.rows);
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Chưa có dữ liệu'.tr, style: TextStyle(color: AppColors.text2));
    final max = rows.fold<num>(0, (a, r) => _n(r['total']) > a ? _n(r['total']) : a);
    return Column(children: [
      for (final r in rows)
        _HBar('${r['name']}', max == 0 ? 0 : _n(r['total']) / max, '${r['total']}',
            trf('{0}: {1} gói\nĐang xử lý {2} · Trúng {3} · Không trúng {4}', [r['name'], r['total'], r['active'], r['won'], r['lost']]),
            color: AppColors.accent),
    ]);
  }
}

class _Upcoming extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const _Upcoming(this.rows);
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Không có gói nào đến hạn nộp trong 30 ngày tới'.tr, style: TextStyle(color: AppColors.text2));
    return Column(children: [
      for (final r in rows)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(color: _n(r['daysLeft']) <= 7 ? AppColors.warningBg : AppColors.infoBg, borderRadius: BorderRadius.circular(6)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${r['daysLeft']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('ngày'.tr, style: TextStyle(fontSize: 10)),
            ]),
          ),
          title: Text('${r['code']} · ${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(trf('Hạn {0} · {1}', [fmtDate(r['deadline']), r['stage'] ?? '']), maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${r['code']}'))),
        ),
    ]);
  }
}

class _Recent extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final bool money;
  const _Recent(this.rows, this.money);
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text('Chưa có gói nào có kết quả'.tr, style: TextStyle(color: AppColors.text2));
    return Column(children: [
      for (final r in rows)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(r['status'] == 'TRUNG' ? Icons.emoji_events_outlined : Icons.close,
              color: r['status'] == 'TRUNG' ? AppColors.success : AppColors.text2),
          title: Text('${r['code']} · ${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${r['investor'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Badge2('${r['label']}', tone: r['status'] == 'TRUNG' ? 'success' : ''),
            if (money && r['status'] == 'TRUNG' && r['value'] != null) Text(fmtMoneyShort(r['value']), style: const TextStyle(fontSize: 12)),
          ]),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${r['code']}'))),
        ),
    ]);
  }
}
