import 'package:flutter/material.dart';

import '../screens/appearance_sheet.dart';
import '../screens/bid_create_screen.dart';
import '../screens/bid_detail_screen.dart';
import '../screens/reports_screen.dart';
import '../widgets/common.dart';
import 'api.dart';
import 'format.dart';
import 'i18n.dart';

/// Dieu huong dung chung: chuyen muc menu (vo HomeShell lang nghe), mo goi, mo bao cao.
/// Dung cho Kich ban nghiep vu, So tay huong dan va lien ket ?page=...&bid=... tren dia chi web.
final ValueNotifier<String?> shellNav = ValueNotifier<String?>(null);

/// Chuyen sang muc menu (key: dashboard, tasks, bids, approvals, pr, library, reports, admin, manual, scenarios)
void openPage(BuildContext context, String key) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  shellNav.value = null;
  shellNav.value = key;
}

Future<void> openBid(BuildContext context, String code, {String? zone}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => BidDetailScreen(code: code, zone: zone)));

Future<void> openCreateBid(BuildContext context) => Navigator.push(context, MaterialPageRoute(builder: (_) => const BidCreateScreen()));

/// Mo 1 bao cao theo ma; bao loi neu vai khong duoc xem
Future<void> openReport(BuildContext context, String code) async {
  try {
    final l = List<Map<String, dynamic>>.from(await Api.I.get('/reports'));
    final r = l.where((x) => x['code'] == code).firstOrNull;
    if (!context.mounted) return;
    if (r == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Vai của bạn chưa được cấp báo cáo này'.tr)));
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReportView(report: r)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }
}

bool _deepLinkDone = false;

/// Xu ly lien ket luc mo trang (chi 1 lan): ?page=bids  ?bid=GT-2026-014&zone=gdt1  ?report=WIN_RATE  ?open=appearance|create
void handleDeepLink(BuildContext context) {
  if (_deepLinkDone) return;
  _deepLinkDone = true;
  final q = Uri.base.queryParameters;
  if (q.isEmpty) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    if (q['page'] != null) shellNav.value = q['page'];
    if (q['bid'] != null) openBid(context, q['bid']!, zone: q['zone']);
    if (q['report'] != null) openReport(context, q['report']!);
    if (q['open'] == 'appearance') showAppearance(context);
    if (q['open'] == 'create') openCreateBid(context);
  });
}

/// Nut nho dang chip de mo 1 doi tuong (dung trong kich ban, so tay)
class LinkChip extends StatelessWidget {
  final String label;
  final String? sub;
  final VoidCallback onTap;
  final IconData? icon;
  const LinkChip(this.label, {super.key, this.sub, required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFFD5DCE6)), borderRadius: BorderRadius.circular(6), color: Colors.white),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 15, color: AppColors.primary), const SizedBox(width: 5)],
            Text(label, style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
            if (sub != null) ...[
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(sub!, style: const TextStyle(fontSize: 12, color: Color(0xFF4D5D73)), overflow: TextOverflow.ellipsis),
              ),
            ],
          ]),
        ),
      );
}


/// Hien loi chung khi khong co du lieu
Widget emptyHint(String text) => EmptyView(text);
