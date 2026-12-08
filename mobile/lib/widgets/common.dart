import '../core/i18n.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';

/// Nhan trang thai co mau theo tong (info / warning / danger / success)
class Badge2 extends StatelessWidget {
  final String text;
  final String? tone;
  final IconData? icon;
  const Badge2(this.text, {super.key, this.tone, this.icon});

  @override
  Widget build(BuildContext context) {
    final t = Tone.of(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: t.fg), const SizedBox(width: 4)],
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.fg, fontSize: 12, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

IconData toneIcon(String? tone) {
  switch (tone) {
    case 'warning':
      return Icons.pause_circle_outline;
    case 'danger':
      return Icons.error_outline;
    case 'success':
      return Icons.check_circle_outline;
    case 'info':
      return Icons.play_circle_outline;
    default:
      return Icons.remove_circle_outline;
  }
}

/// Thanh 5 giai doan (cham)
class StageBar extends StatelessWidget {
  final int stage;
  final String status;
  final String? subStatus;
  final String? tone;
  const StageBar({super.key, required this.stage, required this.status, this.subStatus, this.tone});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++)
        Container(
          width: 14,
          height: 6,
          margin: const EdgeInsets.only(right: 2),
          decoration: BoxDecoration(color: _color(i), borderRadius: BorderRadius.circular(3)),
        ),
    ]);
  }

  Color _color(int i) {
    if (i < stage) return AppColors.primary;
    if (i > stage) return const Color(0xFFD6DDE6);
    if (status == 'TRUNG') return subStatus == 'g5-xong' ? AppColors.primary : AppColors.success;
    if (status == 'TRUOT') return AppColors.danger;
    if (status == 'DONG') return const Color(0xFFB4BFCC);
    return Tone.of(tone).fg;
  }
}

/// Chip giai doan: GĐTn + thanh 5 cham + trang thai con + nguoi giu + co han
class StageChip extends StatelessWidget {
  final Map<String, dynamic> bid;
  final bool compact;
  const StageChip(this.bid, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final v = Map<String, dynamic>.from(bid['view'] ?? {});
    final flag = bid['flag'] as Map?;
    final closed = bid['status'] == 'DONG';
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(trf('GĐT{0}', [bid['stage']]), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.navy)),
      StageBar(stage: bid['stage'] ?? 1, status: bid['status'] ?? 'DANG', subStatus: bid['subStatus'], tone: v['tone']),
      Badge2(closed ? 'Đã đóng'.tr : '${v['label'] ?? ''}', tone: closed ? '' : v['tone'], icon: toneIcon(closed ? '' : v['tone'])),
      if (!compact && v['holderName'] != null)
        Text('· ${v['holderName']}', style: const TextStyle(fontSize: 12, color: AppColors.text2)),
      if (flag != null) Badge2('${flag['short']}', tone: flag['tone'], icon: flag['key'] == 'late' ? Icons.warning_amber : Icons.schedule),
    ]);
  }
}

/// Dong trung tinh khi khong co quyen (khong lo ten muc nhay cam)
class Restricted extends StatelessWidget {
  final String text;
  const Restricted([this.text = '', Key? key]) : super(key: key);
  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.lock_outline, size: 16, color: AppColors.text2),
        const SizedBox(width: 6),
        Text(text.isEmpty ? 'Giới hạn theo quyền'.tr : text, style: const TextStyle(color: AppColors.text2)),
      ]);
}

class SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  final String? subtitle;
  final GlobalKey? anchor;
  const SectionCard({super.key, required this.title, required this.child, this.actions = const [], this.subtitle, this.anchor});

  @override
  Widget build(BuildContext context) {
    return Card(
      key: anchor,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.navy)),
              if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.text2)),
            ])),
            ...actions,
          ]),
          const SizedBox(height: 10),
          child,
        ]),
      ),
    );
  }
}

class KV extends StatelessWidget {
  final String k;
  final String? v;
  final Widget? child;
  const KV(this.k, this.v, {super.key, this.child});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 140, child: Text(k, style: const TextStyle(color: AppColors.text2, fontSize: 13))),
          Expanded(child: child ?? Text(v ?? '—', style: const TextStyle(fontSize: 13))),
        ]),
      );
}

class EmptyView extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyView(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: const Color(0xFFB4BFCC)),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2)),
          ]),
        ),
      );
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorView(this.error, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) {
    final forbidden = error is ApiError && (error as ApiError).status == 403;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(forbidden ? Icons.lock_outline : Icons.cloud_off, size: 48, color: const Color(0xFFB4BFCC)),
          const SizedBox(height: 8),
          Text(forbidden ? 'Bạn chưa có quyền'.tr : 'Có lỗi xảy ra'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('$error', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2)),
          if (onRetry != null) ...[const SizedBox(height: 12), OutlinedButton(onPressed: onRetry, child: Text('Thử lại'.tr))],
        ]),
      ),
    );
  }
}

/// Tai du lieu bat dong bo, co nut thu lai va keo de lam moi
class AsyncView<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  const AsyncView({super.key, required this.load, required this.builder});
  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _f;
  @override
  void initState() {
    super.initState();
    _f = widget.load();
  }

  Future<void> _reload() async {
    final f = widget.load();
    setState(() => _f = f);
    await f.catchError((_) => null as T);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return ErrorView(s.error!, onRetry: _reload);
          return RefreshIndicator(onRefresh: _reload, child: widget.builder(c, s.data as T, _reload));
        },
      );
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? AppColors.danger : AppColors.navy,
    behavior: SnackBarBehavior.floating,
  ));
}

/// Chay mot thao tac, bao loi bang thong bao nho
Future<T?> run<T>(BuildContext context, Future<T> Function() f, {String? ok}) async {
  try {
    final r = await f();
    if (ok != null && context.mounted) toast(context, ok);
    return r;
  } catch (e) {
    if (context.mounted) toast(context, '$e', error: true);
    return null;
  }
}

Future<bool> confirm(BuildContext context, String title, String body, {String? ok, bool danger = false}) async {
  ok ??= 'Đồng ý'.tr;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Hủy'.tr)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok!),
        ),
      ],
    ),
  );
  return r == true;
}

/// Hop thoai nhap van ban
Future<String?> promptText(BuildContext context, String title, {String? label, bool required = false, String? initial}) async {
  label ??= 'Ghi chú'.tr;
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, maxLines: 3, decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text('Hủy'.tr)),
        FilledButton(
          onPressed: () {
            if (required && ctl.text.trim().isEmpty) return;
            Navigator.pop(c, ctl.text.trim());
          },
          child: Text('Xác nhận'.tr),
        ),
      ],
    ),
  );
}

/// Bang du lieu cuon ngang
class SimpleTable extends StatelessWidget {
  final List<String> headers;
  final List<List<String>> rows;
  final List<bool>? numeric;
  const SimpleTable({super.key, required this.headers, required this.rows, this.numeric});
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Padding(padding: EdgeInsets.all(8), child: Text('Không có dữ liệu'.tr, style: TextStyle(color: AppColors.text2)));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 32,
        dataRowMaxHeight: 52,
        columnSpacing: 18,
        headingTextStyle: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 12),
        dataTextStyle: const TextStyle(fontSize: 12, color: Colors.black87),
        columns: [
          for (var i = 0; i < headers.length; i++) DataColumn(label: Text(headers[i]), numeric: numeric != null && numeric![i]),
        ],
        rows: [for (final r in rows) DataRow(cells: [for (final c in r) DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: Text(c)))])],
      ),
    );
  }
}

/// Logo Siam Brothers. iconOnly: chi lay phan bieu tuong (chim + mat troi) ben trai, dung cho menu thu gon
class AppLogo extends StatelessWidget {
  final double height;
  final bool iconOnly;
  const AppLogo({super.key, this.height = 40, this.iconOnly = false});
  @override
  Widget build(BuildContext context) {
    final img = Image.asset('assets/logo.png', height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (!iconOnly) return img;
    // Anh 236x70, bieu tuong chiem ~30% ben trai: giu nguyen kich thuoc anh roi cat lay phan trai
    final full = height * 236 / 70;
    return SizedBox(
      width: full * 0.3,
      height: height,
      child: ClipRect(
        child: OverflowBox(alignment: Alignment.centerLeft, minWidth: full, maxWidth: full, child: img),
      ),
    );
  }
}
