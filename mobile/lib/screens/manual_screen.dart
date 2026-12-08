import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/nav.dart';
import 'appearance_sheet.dart';

/// So tay huong dan: muc luc + tim kiem ben trai, noi dung tung chuong (cac buoc, truong, quy tac,
/// anh chup man hinh, nut mo chuc nang). Noi dung lay tu assets/manual/manual.json (tieng Viet);
/// ban in / PDF la web/manual.html doc cung tep do.
class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});
  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

const _icons = {
  'start': Icons.dashboard_outlined, 'flow': Icons.account_tree_outlined, 'list': Icons.tune, 'add': Icons.post_add,
  'inbox': Icons.inbox_outlined, 'engineering': Icons.engineering_outlined, 'description': Icons.description_outlined,
  'approval': Icons.task_alt, 'trophy': Icons.emoji_events_outlined, 'cart': Icons.shopping_cart_outlined,
  'verified': Icons.verified_outlined, 'chart': Icons.bar_chart, 'admin': Icons.admin_panel_settings_outlined,
  'phone': Icons.phone_android,
};

class _ManualScreenState extends State<ManualScreen> {
  Map<String, dynamic>? _doc;
  String _q = '';
  int _sel = 0;
  final _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/manual/manual.json').then((s) {
      final d = jsonDecode(s) as Map<String, dynamic>;
      _keys.addAll(List.generate((d['chapters'] as List).length, (_) => GlobalKey()));
      if (mounted) setState(() => _doc = d);
    });
  }

  List<Map<String, dynamic>> get _chapters => List<Map<String, dynamic>>.from(_doc?['chapters'] ?? const []);

  /// Chuong khop tu khoa (tim trong tieu de, buoc, truong, quy tac)
  bool _match(Map<String, dynamic> c) {
    if (_q.trim().isEmpty) return true;
    return jsonEncode(c).toLowerCase().contains(_q.trim().toLowerCase());
  }

  void _go(int i) {
    setState(() => _sel = i);
    final c = _keys[i].currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: 0.02);
  }

  @override
  Widget build(BuildContext context) {
    if (_doc == null) return const Center(child: CircularProgressIndicator());
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final chapters = _chapters;
    final body = ListView(padding: const EdgeInsets.all(16), children: [
      Text('${_doc!['subtitle']}', style: const TextStyle(color: AppColors.text2, fontSize: 14, height: 1.5)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.print_outlined, size: 18),
          label: Text('In / lưu PDF'.tr),
          onPressed: () => launchUrl(Uri.base.resolve('manual.html'), webOnlyWindowName: '_blank'),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.route_outlined, size: 18),
          label: Text('Kịch bản nghiệp vụ'.tr),
          onPressed: () => openPage(context, 'scenarios'),
        ),
      ]),
      if (!wide) ...[const SizedBox(height: 10), _search()],
      const SizedBox(height: 14),
      for (var i = 0; i < chapters.length; i++)
        if (_match(chapters[i])) Padding(key: _keys[i], padding: const EdgeInsets.only(bottom: 16), child: _chapter(i + 1, chapters[i])),
    ]);
    if (!wide) return body;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 300,
        margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(10), child: _search()),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 8), children: [
              for (var i = 0; i < chapters.length; i++)
                if (_match(chapters[i]))
                  ListTile(
                    dense: true,
                    selected: i == _sel,
                    selectedTileColor: AppColors.primary.withValues(alpha: 0.08),
                    leading: Icon(_icons[chapters[i]['icon']] ?? Icons.article_outlined, size: 20),
                    title: Text('${i + 1}. ${chapters[i]['title']}', style: const TextStyle(fontSize: 14)),
                    onTap: () => _go(i),
                  ),
            ]),
          ),
        ]),
      ),
      Expanded(child: body),
    ]);
  }

  Widget _search() => TextField(
        decoration: InputDecoration(hintText: 'Tìm trong sổ tay...'.tr, prefixIcon: const Icon(Icons.search, size: 20)),
        onChanged: (v) => setState(() => _q = v),
      );

  Widget _chapter(int n, Map<String, dynamic> c) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(_icons[c['icon']] ?? Icons.article_outlined, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('$n. ${c['title']}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.navy))),
            ]),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text('${c['intro'] ?? ''}', style: const TextStyle(color: AppColors.text2, height: 1.45)),
          ),
          for (var i = 0; i < (c['sections'] as List).length; i++) _section('$n.${i + 1}', Map<String, dynamic>.from(c['sections'][i])),
          const SizedBox(height: 8),
        ]),
      );

  Widget _section(String no, Map<String, dynamic> s) {
    final steps = List<String>.from(s['steps'] ?? const []);
    final fields = List<List>.from(s['fields'] ?? const []);
    final rules = List<String>.from(s['rules'] ?? const []);
    final notes = List<String>.from(s['notes'] ?? const []);
    final images = List<Map<String, dynamic>>.from(s['images'] ?? const []);
    final opens = List<Map<String, dynamic>>.from(s['open'] ?? const []);
    Widget head(String t) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Text(t.toUpperCase(), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: 0.4)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
          Text('$no ${s['title']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy)),
          if (s['who'] != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Text('${s['who']}', style: TextStyle(fontSize: 12, color: AppColors.primary)),
            ),
        ]),
        if (s['intro'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${s['intro']}', style: const TextStyle(color: AppColors.text2))),
        if (steps.isNotEmpty) const SizedBox(height: 10),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 12, backgroundColor: AppColors.primary, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12))),
              const SizedBox(width: 12),
              Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: _rich(steps[i]))),
            ]),
          ),
        if (fields.isNotEmpty) ...[
          head('Các trường và nút trên màn hình'.tr),
          Table(
            columnWidths: const {0: FlexColumnWidth(1.1), 1: FlexColumnWidth(2), 2: FlexColumnWidth(2)},
            border: TableBorder(horizontalInside: const BorderSide(color: AppColors.border), bottom: const BorderSide(color: AppColors.border)),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: AppColors.bg),
                children: [for (final h in ['Tên'.tr, 'Ý nghĩa'.tr, 'Quy tắc / giá trị'.tr]) _cell(h, bold: true)],
              ),
              for (final f in fields) TableRow(children: [for (var k = 0; k < 3; k++) _cell(k < f.length ? '${f[k]}' : '')]),
            ],
          ),
        ],
        if (rules.isNotEmpty) ...[
          head('Quy tắc hệ thống tự kiểm tra'.tr),
          for (final r in rules) _bullet(r),
        ],
        if (notes.isNotEmpty) ...[
          head('Lưu ý'.tr),
          for (final r in notes) _bullet(r),
        ],
        for (final img in images) _image(img),
        if (opens.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in opens)
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text('${o['label']}'),
                  onPressed: () {
                    if (o['page'] != null) openPage(context, '${o['page']}');
                    if (o['report'] != null) openReport(context, '${o['report']}');
                    if (o['open'] == 'create') openCreateBid(context);
                    if (o['open'] == 'appearance') showAppearance(context);
                  },
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _cell(String t, {bool bold = false}) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7), child: Text(t, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.normal, fontSize: 13)));

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: _rich(t))]),
      );

  /// Van ban co **dam**
  Widget _rich(String t) {
    final parts = t.split('**');
    return Text.rich(TextSpan(style: const TextStyle(height: 1.45, fontSize: 14), children: [
      for (var i = 0; i < parts.length; i++) TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
    ]));
  }

  Widget _image(Map<String, dynamic> img) {
    final path = 'assets/manual/img/${img['src']}';
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => showDialog(
            context: context,
            builder: (c) => Dialog(
              insetPadding: const EdgeInsets.all(20),
              child: InteractiveViewer(maxScale: 4, child: Image.asset(path)),
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 900),
            decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(6)),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(path, width: (img['width'] as num?)?.toDouble(), errorBuilder: (_, __, ___) => Padding(padding: const EdgeInsets.all(20), child: Text('(${img['src']})'))),
          ),
        ),
        if (img['caption'] != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('${img['caption']}', style: const TextStyle(fontSize: 12, color: AppColors.text2, fontStyle: FontStyle.italic))),
      ]),
    );
  }
}
