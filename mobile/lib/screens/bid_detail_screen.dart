import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/app_mode.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import 'bid_money_screens.dart';

/// P05 Ho so goi thau: mot trang cuon dai; khu nao khong co quyen chi hien "Gioi han theo quyen".
class BidDetailScreen extends StatefulWidget {
  final String code;
  final String? zone;
  const BidDetailScreen({super.key, required this.code, this.zone});
  @override
  State<BidDetailScreen> createState() => _BidDetailScreenState();
}

class _BidDetailScreenState extends State<BidDetailScreen> {
  Map<String, dynamic>? _b;
  Object? _err;
  final Map<String, GlobalKey> _keys = {};
  bool _scrolled = false;

  GlobalKey _k(String zone) => _keys.putIfAbsent(zone, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('/bids/${widget.code}');
      setState(() {
        _b = Map<String, dynamic>.from(r);
        _err = null;
      });
      if (!_scrolled && widget.zone != null) {
        _scrolled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(widget.zone!));
      }
    } catch (e) {
      setState(() => _err = e);
    }
  }

  void _scrollTo(String zone) {
    final key = _keys[zone] ?? _keys[zone.split('-').first];
    final ctx = key?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 400), alignment: 0.05);
  }

  String _acc(String area) => '${_b?['access']?[area] ?? 'NONE'}';
  bool _see(String area) => _acc(area) != 'NONE';
  // App dien thoai chi xem ho so de duyet: khong sua noi dung
  bool _edit(String area) => !kApprovalOnly && _acc(area) == 'EDIT';

  @override
  Widget build(BuildContext context) {
    final b = _b;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.code),
        actions: [
          if (b != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.toc),
              tooltip: 'Mục lục',
              onSelected: _scrollTo,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'tongquan', child: Text('Tổng quan')),
                if (_see('ke-hoach')) const PopupMenuItem(value: 'ke-hoach', child: Text('Kế hoạch và phân công')),
                const PopupMenuItem(value: 'gdt1', child: Text('GĐT1 · Tiếp nhận HSMT')),
                const PopupMenuItem(value: 'gdt2', child: Text('GĐT2 · Bóc tách')),
                const PopupMenuItem(value: 'gdt3', child: Text('GĐT3 · Lập HSDT')),
                const PopupMenuItem(value: 'gdt4', child: Text('GĐT4 · Duyệt và nộp')),
                if (b['status'] == 'TRUNG') const PopupMenuItem(value: 'gdt5', child: Text('GĐT5 · Sau thầu')),
                const PopupMenuItem(value: 'files', child: Text('Tệp')),
                const PopupMenuItem(value: 'chat', child: Text('Trao đổi · Nhật ký')),
              ],
            ),
        ],
      ),
      body: _err != null
          ? ErrorView(_err!, onRetry: _load)
          : b == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 100),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _header(b),
                    _overview(b),
                    if (_see('ke-hoach') && b['plan'] != null) _planSection(b),
                    _gdt1(b),
                    _gdt2(b),
                    _gdt3(b),
                    _gdt4(b),
                    if (b['status'] == 'TRUNG') _gdt5(b),
                    _files(b),
                    _ChatAndLog(code: widget.code, anchor: _k('chat')),
                  ]),
                )),
      bottomNavigationBar: b == null ? null : _actionBar(b),
    );
  }

  // ======================================================== dau trang
  Widget _header(Map<String, dynamic> b) {
    final stages = List<Map<String, dynamic>>.from(b['stages']);
    final v = Map<String, dynamic>.from(b['view']);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${b['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.navy)),
        const SizedBox(height: 8),
        Row(children: [
          for (final s in stages)
            Expanded(
              child: InkWell(
                onTap: () => _scrollTo('gdt${s['n']}'),
                child: Column(children: [
                  Container(height: 6, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: _stageColor(s['state'], v['tone']), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(height: 3),
                  Text('${s['code']}', style: TextStyle(fontSize: 11, fontWeight: s['state'] == 'cur' ? FontWeight.w800 : FontWeight.w500)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        StageChip(b),
        if (v['todo'] != null && '${v['todo']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Việc tiếp theo: ${v['todo']}', style: const TextStyle(color: AppColors.text2))),
      ]),
    );
  }

  Color _stageColor(String st, String? tone) {
    switch (st) {
      case 'done':
        return AppColors.primary;
      case 'cur':
        return Tone.of(tone).fg;
      case 'fail':
        return AppColors.danger;
      case 'closed':
        return const Color(0xFFB4BFCC);
      default:
        return const Color(0xFFD6DDE6);
    }
  }

  // ======================================================== tong quan
  Widget _overview(Map<String, dynamic> b) {
    final canEdit = _edit('tongquan');
    return SectionCard(
      anchor: _k('tongquan'),
      title: 'Tổng quan',
      actions: [if (canEdit) IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Sửa thông tin', onPressed: () => _editInfo(b))],
      child: Column(children: [
        KV('Mã gói', '${b['code']}'),
        KV('Chủ đầu tư', b['investor']),
        KV('Hình thức', b['method']),
        KV('Vùng nuôi', b['region']),
        KV('Cấu hình', '${b['product'] ?? '—'} · SL ${b['quantity'] ?? '—'}'),
        KV('Giá trị dự kiến', null, child: _see('gdt3-gia') ? Text(fmtMoney(b['estValue'])) : const Restricted()),
        KV('Hạn nộp thầu', fmtDate(b['submitDeadline'])),
        KV('Hạn giai đoạn', b['flag'] == null ? fmtDate(b['stageDue']) : '${fmtDate(b['stageDue'])} · ${b['flag']['label']}'),
        KV('Người phụ trách', '${b['owner'] ?? '—'} · ${b['department'] ?? ''}'),
        KV('Kết quả', '${b['result']}${b['reason'] != null ? ' · ${b['reason']}' : ''}'),
        KV('Tạo bởi', '${b['createdBy'] ?? '—'} · ${fmtDate(b['createdAt'])}'),
        if ((b['restricted'] as List).isNotEmpty)
          const Padding(padding: EdgeInsets.only(top: 6), child: Restricted('Một số khu bị giới hạn theo quyền của vai bạn')),
      ]),
    );
  }

  Future<void> _editInfo(Map<String, dynamic> b) async {
    final s = context.read<Session>();
    MapEntry<String, String> e(Map m) => MapEntry('${m['code']}', '${m['name']}');
    final r = await showForm(context, 'Sửa thông tin gói', [
      F('name', 'Tên gói', required: true, initial: b['name'], type: 'multiline'),
      F('quantity', 'Số lượng', type: 'num', initial: b['quantity']),
      F('investorCode', 'Chủ đầu tư', type: 'select', options: s.cat('INVESTOR').map(e).toList(), initial: b['investorCode']),
      F('methodCode', 'Hình thức', type: 'select', options: s.cat('METHOD').map(e).toList(), initial: b['methodCode']),
      F('regionCode', 'Vùng nuôi', type: 'select', options: s.cat('REGION').map(e).toList(), initial: b['regionCode']),
      F('submitDeadline', 'Hạn nộp thầu', type: 'date', initial: b['submitDeadline']),
      if (_edit('gdt3-gia')) F('estValue', 'Giá trị dự kiến (đồng)', type: 'num', initial: b['estValue']),
    ]);
    if (r == null || !mounted) return;
    final ok = await run(context, () => Api.I.put('/bids/${b['code']}', r), ok: 'Đã cập nhật');
    if (ok != null) _load();
  }

  // ======================================================== ke hoach
  Widget _planSection(Map<String, dynamic> b) {
    final p = Map<String, dynamic>.from(b['plan']);
    final sum = Map<String, dynamic>.from(p['summary']);
    final tasks = List<Map<String, dynamic>>.from(p['tasks']);
    const names = {0: 'GĐT0 · Khởi tạo', 1: 'GĐT1', 2: 'GĐT2', 3: 'GĐT3', 4: 'GĐT4', 9: 'Mua hàng PR'};
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final t in tasks) {
      groups.putIfAbsent((t['stage'] as num).toInt(), () => []).add(t);
    }
    return SectionCard(
      anchor: _k('ke-hoach'),
      title: 'Kế hoạch và phân công',
      subtitle: sum['confirmed'] == true ? 'Trưởng ban đã xác nhận phân công' : 'Chờ Trưởng ban xác nhận phân công',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LinearProgressIndicator(value: ((sum['percent'] ?? 0) as num) / 100, minHeight: 8, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Badge2('${sum['percent']}% · ${sum['done']}/${sum['total']} việc', tone: 'info'),
          if ((sum['late'] as num) > 0) Badge2('${sum['late']} trễ', tone: 'danger'),
          if ((sum['blocked'] as num) > 0) Badge2('${sum['blocked']} bị chặn', tone: 'danger'),
          if (sum['slackDays'] != null)
            Badge2((sum['slackDays'] as num) >= 0 ? 'Dự báo dư ${sum['slackDays']} ngày' : 'Dự báo trễ ${-(sum['slackDays'] as num)} ngày',
                tone: (sum['slackDays'] as num) >= 0 ? 'success' : 'danger'),
        ]),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Xem ${tasks.length} việc'),
          children: [
            for (final e in groups.entries) ...[
              Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(top: 8), child: Text(names[e.key] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)))),
              for (final t in e.value) _taskRow(b, t),
            ],
          ],
        ),
      ]),
    );
  }

  Widget _taskRow(Map<String, dynamic> b, Map<String, dynamic> t) {
    const st = {
      'READY': ['Đến lượt', 'info'], 'WAITING': ['Chờ', ''], 'LATE': ['Trễ', 'danger'], 'LATE_WAITING': ['Trễ', 'danger'],
      'BLOCKED': ['Bị chặn', 'danger'], 'DONE': ['Xong', 'success'], 'SKIPPED': ['Bỏ qua', ''],
    };
    final x = st[t['state']] ?? ['${t['state']}', ''];
    final me = context.read<Session>().me?['id'];
    final canUpdate = _edit('ke-hoach') || (!kApprovalOnly && t['assigneeId'] == me);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text('${t['code']} · ${t['name']}'),
      subtitle: Text('${t['assigneeName'] ?? '(chưa giao)'} · Hạn ${fmtDate(t['dueDate'])}${t['note'] != null ? ' · ${t['note']}' : ''}'),
      trailing: Badge2(x[0], tone: x[1]),
      onTap: !canUpdate || t['status'] == 'DONE' || t['status'] == 'SKIPPED'
          ? null
          : () async {
              final r = await showForm(context, 'Cập nhật việc ${t['code']}', [
                F('status', 'Trạng thái', type: 'select', required: true, initial: t['status'], options: const [
                  MapEntry('TODO', 'Chưa bắt đầu'), MapEntry('DOING', 'Đang làm'), MapEntry('DONE', 'Xong'), MapEntry('BLOCKED', 'Bị chặn (ghi lý do)'),
                ]),
                F('note', 'Ghi chú / lý do bị chặn', type: 'multiline', initial: t['note']),
              ]);
              if (r == null || !mounted) return;
              final ok = await run(context, () => Api.I.patch('/bids/${b['code']}/tasks/${t['id']}', r), ok: 'Đã cập nhật việc');
              if (ok != null) _load();
            },
    );
  }

  // ======================================================== GĐT1
  Widget _gdt1(Map<String, dynamic> b) {
    if (!_see('gdt1')) return SectionCard(anchor: _k('gdt1'), title: 'GĐT1 · Tiếp nhận HSMT', child: const Restricted());
    final sc = b['screening'] as Map?;
    return SectionCard(
      anchor: _k('gdt1'),
      title: 'GĐT1 · Tiếp nhận HSMT',
      subtitle: 'HSMT, đánh giá sơ bộ, quyết định tham gia',
      child: sc == null
          ? const Text('Chưa có phiếu đánh giá sơ bộ', style: TextStyle(color: AppColors.text2))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Điểm sơ bộ: ${sc['score']}/100', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Badge2('${sc['recommend']}', tone: sc['recommend'] == 'Nên tham gia' ? 'success' : sc['recommend'] == 'Cân nhắc' ? 'warning' : 'danger'),
              ]),
              if ((sc['mustFail'] as List?)?.isNotEmpty == true) Text('Không đạt bắt buộc: ${(sc['mustFail'] as List).join('; ')}', style: const TextStyle(color: AppColors.danger)),
              if (sc['legal'] != null) KV('Điều khoản pháp lý', '${sc['legal']}'),
              if (sc['warrantyMonths'] != null) KV('Bảo hành', '${sc['warrantyMonths']} tháng'),
              if (sc['note'] != null) KV('Ghi chú', '${sc['note']}'),
              KV('Người đánh giá', '${sc['by'] ?? ''}'),
            ]),
    );
  }

  // ======================================================== GĐT2
  Widget _gdt2(Map<String, dynamic> b) {
    final cards = List<Map<String, dynamic>>.from(b['cards'] ?? const []);
    const labels = {
      'drawing': 'Bản vẽ', 'weightKg': 'Khối lượng (kg)', 'capacityPerDay': 'Công suất (lồng/ngày)', 'shifts': 'Số ca',
      'productionDays': 'Số ngày sản xuất', 'reserveDays': 'Dự phòng (ngày)', 'trucks': 'Số xe', 'trips': 'Số chuyến', 'km': 'Quãng đường (km)',
      'transportDays': 'Số ngày vận chuyển', 'note': 'Ghi chú',
    };
    const st = {'CHUA': ['Chưa gửi yêu cầu', ''], 'DANG': ['Đang làm', 'info'], 'CHO': ['Chờ chốt', 'warning'], 'CHOT': ['Đã chốt', 'success']};
    return SectionCard(
      anchor: _k('gdt2'),
      title: 'GĐT2 · Bóc tách kỹ thuật',
      subtitle: 'R&D (bản vẽ, BOM) · Nhà máy (công suất, số ngày) · Vận tải (xe, chuyến)',
      child: Column(children: [
        if (cards.isEmpty) const Restricted(),
        for (final c in cards)
          Container(
            key: _k(c['area']),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Thẻ ${c['unitName']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                Badge2(st[c['status']]![0], tone: st[c['status']]![1]),
              ]),
              if (c['assignee'] != null) Text('Người làm: ${c['assignee']} · Hạn ${fmtDate(c['dueDate'])}', style: const TextStyle(fontSize: 12, color: AppColors.text2)),
              if (c['result'] is Map) ...[
                const SizedBox(height: 6),
                for (final e in (c['result'] as Map).entries)
                  if (e.key != 'bom') KV(labels[e.key] ?? '${e.key}', '${e.value}'),
                if ((c['result'] as Map)['bom'] is List)
                  SimpleTable(
                    headers: const ['Mã', 'Vật tư', 'ĐVT', 'SL'],
                    numeric: const [false, false, false, true],
                    rows: [for (final l in (c['result'] as Map)['bom'] as List) ['${l['code'] ?? ''}', '${l['name'] ?? ''}', '${l['uom'] ?? ''}', fmtNum(l['qty'])]],
                  ),
              ],
              if (c['note'] != null && c['result'] is! Map) Text('Ghi chú: ${c['note']}', style: const TextStyle(fontSize: 12)),
            ]),
          ),
      ]),
    );
  }

  // ======================================================== GĐT3
  Widget _gdt3(Map<String, dynamic> b) {
    final price = b['price'] as Map?;
    final hq = b['hq'] as Map?;
    return SectionCard(
      anchor: _k('gdt3'),
      title: 'GĐT3 · Lập HSDT',
      subtitle: 'Năng lực · Kỹ thuật · Giá · Hiệu quả kinh doanh (nội bộ)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KV('Năng lực', null, child: _see('gdt3-nl') ? Text(_edit('gdt3-nl') ? 'Được sửa · tải tệp ở mục Tệp' : 'Chỉ xem') : const Restricted()),
        KV('Kỹ thuật', null, child: _see('gdt3-kt') ? Text(_edit('gdt3-kt') ? 'Được sửa · tải tệp ở mục Tệp' : 'Chỉ xem') : const Restricted()),
        const Divider(),
        Container(key: _k('gdt3-gia')),
        Row(children: [
          const Expanded(child: Text('Bảng giá dự thầu', style: TextStyle(fontWeight: FontWeight.w700))),
          if (_edit('gdt3-gia') && (b['stage'] == 3 || b['subStatus'] == 'g4-tra') && price?['locked'] != true)
            TextButton.icon(
              icon: const Icon(Icons.edit, size: 16),
              label: const Text('Lập / sửa giá'),
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PriceEditor(code: '${b['code']}', price: price)));
                if (ok == true) _load();
              },
            ),
        ]),
        if (!_see('gdt3-gia'))
          const Restricted()
        else if (price == null)
          const Text('Chưa lập bảng giá', style: TextStyle(color: AppColors.text2))
        else ...[
          Wrap(spacing: 8, children: [
            Text('Tổng: ${fmtMoney(price['total'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
            Badge2('Phiên bản ${price['version']}', tone: 'info'),
            Badge2(price['locked'] == true ? 'Đã chốt' : 'Nháp', tone: price['locked'] == true ? 'success' : 'warning'),
          ]),
          SimpleTable(
            headers: const ['Hạng mục', 'ĐVT', 'SL', 'Đơn giá', 'Thành tiền'],
            numeric: const [false, false, true, true, true],
            rows: [for (final i in price['items'] as List) ['${i['name']}', '${i['unit'] ?? ''}', fmtNum(i['qty']), fmtNum(i['unitPrice']), fmtNum(i['amount'])]],
          ),
        ],
        const Divider(),
        Container(key: _k('gdt3-hq')),
        Row(children: [
          const Expanded(child: Text('Hiệu quả kinh doanh (nội bộ)', style: TextStyle(fontWeight: FontWeight.w700))),
          if (_edit('gdt3-hq') && (b['stage'] == 3 || b['subStatus'] == 'g4-tra'))
            TextButton.icon(
              icon: const Icon(Icons.edit, size: 16),
              label: const Text('Lập chi phí'),
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => CostEditor(code: '${b['code']}', hq: hq)));
                if (ok == true) _load();
              },
            ),
        ]),
        if (hq == null) const Restricted() else _hqView(Map<String, dynamic>.from(hq)),
      ]),
    );
  }

  Widget _hqView(Map<String, dynamic> hq) {
    final c = Map<String, dynamic>.from(hq['calc']);
    const st = {'CHUA': ['Chưa lập', ''], 'DANG': ['Đang lập', 'info'], 'CHO': ['Chờ xác nhận', 'warning'], 'XACNHAN': ['Đã xác nhận', 'success'], 'HET_HIEU_LUC': ['Hết hiệu lực (giá đã đổi)', 'danger']};
    final level = c['level'];
    final rows = List<Map<String, dynamic>>.from(hq['rows']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        Badge2(st[hq['status']]?[0] ?? '${hq['status']}', tone: st[hq['status']]?[1]),
        if (rows.isNotEmpty) Badge2('Biên ${c['margin']}% · ${c['levelLabel']}', tone: level == 'DAT' ? 'success' : level == 'SAT' ? 'warning' : 'danger'),
        Text('Ngưỡng ${hq['threshold']['min']}%', style: const TextStyle(fontSize: 12, color: AppColors.text2)),
      ]),
      if (rows.isNotEmpty) ...[
        KV('Giá (${hq['priceSource']})', fmtMoney(c['price'])),
        KV('Tổng chi phí', fmtMoney(c['totalCost'])),
        KV('Lợi nhuận', fmtMoney(c['profit'])),
        KV('Giá sàn', fmtMoney(c['floor'])),
        SimpleTable(
          headers: const ['Nhóm', 'Hạng mục', 'Thành tiền'],
          numeric: const [false, false, true],
          rows: [for (final r in rows) ['${r['group']}', '${r['name'] ?? ''}', fmtNum(r['amount'])]],
        ),
      ],
      if (hq['explanation'] != null) KV('Giải trình', '${hq['explanation']}'),
      if (hq['confirmedBy'] != null) KV('Xác nhận', '${hq['confirmedBy']} · ${fmtDateTime(hq['confirmedAt'])}'),
    ]);
  }

  // ======================================================== GĐT4
  Widget _gdt4(Map<String, dynamic> b) {
    if (!_see('gdt4')) return SectionCard(anchor: _k('gdt4'), title: 'GĐT4 · Duyệt và nộp', child: const Restricted());
    final aps = List<Map<String, dynamic>>.from(b['approvals'] ?? const []);
    final res = b['bidResult'] as Map?;
    final an = b['analysis'] as Map?;
    const st = {'WAITING': ['Chưa tới', ''], 'PENDING': ['Đang chờ', 'warning'], 'APPROVED': ['Đã duyệt', 'success'], 'RETURNED': ['Trả lại', 'danger'], 'SKIPPED': ['Bỏ qua', '']};
    return SectionCard(
      anchor: _k('gdt4'),
      title: 'GĐT4 · Duyệt và nộp',
      subtitle: 'Chuỗi duyệt theo giá trị: cấp 2 Trưởng ban · cấp 3 Giám đốc · cấp 4 Chủ tịch',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (aps.isEmpty) const Text('Chưa trình duyệt', style: TextStyle(color: AppColors.text2)),
        for (final a in aps)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, backgroundColor: Tone.of(st[a['status']]![1]).bg, child: Text('${a['level']}', style: TextStyle(color: Tone.of(st[a['status']]![1]).fg))),
            title: Text('Vòng ${a['round']} · Cấp ${a['level']} · ${a['approverRoleName']}'),
            subtitle: Text([if (a['approver'] != null) '${a['approver']}', if (a['actedAt'] != null) fmtDateTime(a['actedAt']), if (a['comment'] != null) '"${a['comment']}"'].join(' · ')),
            trailing: Badge2(st[a['status']]![0], tone: st[a['status']]![1]),
          ),
        if (res != null) ...[
          const Divider(),
          if (res['submittedAt'] != null) KV('Đã nộp', '${fmtDate(res['submittedAt'])} · ${res['channel'] ?? ''}'),
          if (res['win'] != null) KV('Kết quả', res['win'] == true ? 'Trúng thầu' : 'Không trúng'),
          if (res['winPrice'] != null) KV('Giá trúng', res['winPrice'] is num ? fmtMoney(res['winPrice']) : '${res['winPrice']}'),
        ],
        if (an != null) ...[
          const Divider(),
          const Text('Phân tích sau thầu', style: TextStyle(fontWeight: FontWeight.w700)),
          KV('Lý do', '${an['reason'] ?? '—'}'),
          KV('Nhà thầu trúng', '${an['rivalName'] ?? '—'}'),
          KV('Giá nhà thầu trúng', an['rivalPrice'] is num ? fmtMoney(an['rivalPrice']) : '${an['rivalPrice'] ?? '—'}'),
          KV('Bài học', '${an['lessons'] ?? '—'}'),
        ],
      ]),
    );
  }

  // ======================================================== GĐT5
  Widget _gdt5(Map<String, dynamic> b) {
    final steps = List<Map<String, dynamic>>.from(b['postSteps'] ?? const []);
    const labels = {
      'resultDate': 'Ngày có kết quả', 'winPrice': 'Giá trúng', 'rounds': 'Số vòng thương thảo', 'agreedPrice': 'Giá chốt', 'contractNo': 'Số hợp đồng',
      'contractValue': 'Giá trị hợp đồng', 'signedAt': 'Ngày ký', 'guaranteeAmount': 'Bảo đảm thực hiện', 'handoverAt': 'Ngày bàn giao',
      'productionStart': 'Bắt đầu sản xuất', 'productionEnd': 'Kết thúc sản xuất', 'deliveries': 'Số đợt giao', 'batchesDone': 'Đợt đã giao',
      'batchesTotal': 'Tổng đợt', 'acceptanceAt': 'Ngày nghiệm thu', 'certificate': 'Chứng chỉ', 'warrantyMonths': 'Bảo hành (tháng)',
      'actualCost': 'Chi phí thực tế', 'lessons': 'Bài học', 'note': 'Ghi chú',
    };
    return SectionCard(
      anchor: _k('gdt5'),
      title: 'GĐT5 · Sau thầu (8 bước)',
      child: Column(children: [
        for (final s in steps)
          ExpansionTile(
            key: _k(s['area']),
            tilePadding: EdgeInsets.zero,
            leading: Icon(s['status'] == 'DONE' ? Icons.check_circle : Icons.radio_button_unchecked, color: s['status'] == 'DONE' ? AppColors.success : const Color(0xFFB4BFCC)),
            title: Text('${s['code']} · ${s['name']}'),
            subtitle: Text('${s['phase']}${s['doneAt'] != null ? ' · ${s['doneBy'] ?? ''} ${fmtDate(s['doneAt'])}' : ''}', style: const TextStyle(fontSize: 11)),
            children: [
              if (s['restricted'] == true)
                const Restricted()
              else if (s['data'] is Map)
                for (final e in (s['data'] as Map).entries)
                  KV(labels[e.key] ?? '${e.key}', e.value is num && '${e.key}'.toLowerCase().contains(RegExp('price|value|amount|cost')) ? fmtMoney(e.value) : (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch('${e.value}') ? fmtDate(e.value) : '${e.value ?? '—'}'))
              else
                const Text('Chưa thực hiện', style: TextStyle(color: AppColors.text2)),
            ],
          ),
      ]),
    );
  }

  // ======================================================== tep
  Widget _files(Map<String, dynamic> b) {
    final files = List<Map<String, dynamic>>.from(b['files'] ?? const []);
    final areas = (b['access'] as Map).entries.where((e) => e.value == 'EDIT').map((e) => '${e.key}').toList();
    return SectionCard(
      anchor: _k('files'),
      title: 'Tệp của gói',
      subtitle: 'Chỉ hiện tệp ở khu bạn được xem',
      actions: [if (!kApprovalOnly && areas.isNotEmpty) IconButton(icon: const Icon(Icons.upload_file), tooltip: 'Tải tệp lên', onPressed: () => _upload(b, areas))],
      child: files.isEmpty
          ? const Text('Chưa có tệp', style: TextStyle(color: AppColors.text2))
          : Column(children: [
              for (final f in files)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined),
                  title: Text('${f['fileName']} (v${f['version']})'),
                  subtitle: Text('${f['area']} · ${f['uploadedBy'] ?? ''} · ${fmtDateTime(f['uploadedAt'])}'),
                  trailing: IconButton(icon: const Icon(Icons.download), onPressed: () => run(context, () => Api.I.openDownload('/bids/${b['code']}/files/${f['id']}'))),
                ),
            ]),
    );
  }

  Future<void> _upload(Map<String, dynamic> b, List<String> areas) async {
    final area = await showForm(context, 'Tải tệp lên', [
      F('area', 'Khu', type: 'select', required: true, options: [for (final a in areas) MapEntry(a, a)], initial: areas.contains('gdt1') ? 'gdt1' : areas.first),
    ], ok: 'Chọn tệp');
    if (area == null || !mounted) return;
    final pick = await FilePicker.pickFiles();
    if (pick.isEmpty || !mounted) return;
    final f = pick.first;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    await run(context, () async {
      final req = http.MultipartRequest('POST', Api.I.uri('/bids/${b['code']}/files', {'area': area['area']}));
      req.headers['Authorization'] = 'Bearer ${Api.I.token}';
      req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: f.name));
      final r = await req.send();
      if (r.statusCode >= 300) throw ApiError(r.statusCode, 'Tải lên thất bại (${r.statusCode})');
    }, ok: 'Đã tải lên ${f.name}');
    _load();
  }

  // ======================================================== thao tac
  Widget? _actionBar(Map<String, dynamic> b) {
    final acts = List<Map<String, dynamic>>.from(b['actions'] ?? const [])
        .where((a) => !kApprovalOnly || kMobileBidActions.contains('${a['code']}'))
        .toList();
    if (acts.isEmpty) return null;
    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
        padding: const EdgeInsets.all(8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final a in acts)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: a['tone'] == 'primary'
                    ? FilledButton(onPressed: () => _do(b, a), child: Text('${a['label']}'))
                    : OutlinedButton(
                        style: a['tone'] == 'danger' ? OutlinedButton.styleFrom(foregroundColor: AppColors.danger) : null,
                        onPressed: () => _do(b, a),
                        child: Text('${a['label']}'),
                      ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _do(Map<String, dynamic> b, Map<String, dynamic> a) async {
    final s = context.read<Session>();
    final code = '${a['code']}';
    final param = a['param'] as String?;
    MapEntry<String, String> e(Map m) => MapEntry('${m['code']}', '${m['name']}');
    Map<String, dynamic>? body = {};
    switch (code) {
      case 'screening':
        final items = List<Map<String, dynamic>>.from(s.catalog['screening']?['items'] ?? const []);
        final r = await showForm(context, 'Phiếu đánh giá sơ bộ', [
          for (final i in items) F('${i['id']}', '${i['text']} (${i['w']} điểm${i['must'] == true ? ', bắt buộc' : ''})', type: 'bool'),
          const F('legal', 'Điều khoản pháp lý, thông tin chung', type: 'multiline'),
          const F('warrantyMonths', 'Thời hạn bảo hành yêu cầu (tháng)', type: 'num'),
          const F('note', 'Ghi chú (QCĐP, hạt nhựa HDPE PE100 MFI...)', type: 'multiline'),
        ], intro: 'Đánh dấu các tiêu chí đạt; hệ thống tính điểm và khuyến nghị.');
        if (r == null) return;
        body = {'answers': {for (final i in items) '${i['id']}': r['${i['id']}'] == true}, 'legal': r['legal'], 'warrantyMonths': r['warrantyMonths'], 'note': r['note']};
        break;
      case 'decide':
        body = await showForm(context, 'Quyết định tham gia', [
          const F('participate', 'Tham gia gói thầu này', type: 'bool', initial: true),
          F('reasonCode', 'Lý do nếu không tham gia', type: 'select', options: s.cat('REASON').map(e).toList()),
          const F('note', 'Ghi chú', type: 'multiline'),
        ]);
        break;
      case 'card-request':
        final users = List<Map<String, dynamic>>.from(await Api.I.get('/lookup/users', {'role': param}));
        if (!mounted) return;
        body = await showForm(context, a['label'], [
          F('assigneeId', 'Người nhận', type: 'select', options: [for (final u in users) MapEntry('${u['id']}', '${u['fullName']}')], initial: users.isEmpty ? null : '${users.first['id']}'),
          const F('dueDate', 'Hạn trả kết quả', type: 'date'),
          const F('note', 'Yêu cầu / ghi chú', type: 'multiline'),
        ]);
        break;
      case 'card-submit':
        body = await _cardResult(b, param!);
        break;
      case 'card-reopen':
      case 'return-hq':
      case 'return':
        final t = await promptText(context, a['label'], label: 'Lý do / ý kiến', required: true);
        if (t == null) return;
        body = {'note': t, 'comment': t};
        break;
      case 'approve':
        final t = await promptText(context, a['label'], label: 'Ý kiến (không bắt buộc)');
        if (t == null) return;
        body = {'comment': t.isEmpty ? null : t};
        break;
      case 'confirm-hq':
        final hq = b['hq'] as Map?;
        final below = hq?['calc']?['level'] == 'DUOI';
        final t = await promptText(context, a['label'], label: below ? 'Giải trình (biên dưới ngưỡng, bắt buộc)' : 'Giải trình / ghi chú', required: below, initial: hq?['explanation']);
        if (t == null) return;
        body = {'explanation': t};
        break;
      case 'record-submission':
        body = await showForm(context, a['label'], [
          F('submittedAt', 'Ngày nộp', type: 'date', initial: isoDate(DateTime.now())),
          const F('channel', 'Hình thức nộp', initial: 'Hệ thống mạng đấu thầu quốc gia'),
          const F('note', 'Ghi chú', type: 'multiline'),
        ]);
        break;
      case 'record-result':
        body = await showForm(context, a['label'], [
          const F('win', 'Trúng thầu', type: 'bool'),
          F('resultDate', 'Ngày có kết quả', type: 'date', initial: isoDate(DateTime.now())),
          if (_see('gdt3-gia')) const F('winPrice', 'Giá trúng thầu (đồng)', type: 'num'),
          const F('note', 'Ghi chú', type: 'multiline'),
        ]);
        break;
      case 'analysis':
        body = await showForm(context, a['label'], [
          F('reasonCode', 'Lý do không trúng', type: 'select', required: true, options: s.cat('REASON').map(e).toList()),
          const F('rivalName', 'Nhà thầu trúng'),
          if (_see('gdt3-gia')) const F('rivalPrice', 'Giá nhà thầu trúng (đồng)', type: 'num'),
          const F('techScore', 'Điểm kỹ thuật'),
          const F('lessons', 'Bài học', type: 'multiline', required: true),
        ]);
        break;
      case 'post-step':
        final r = await showForm(context, a['label'], _postFields(param!));
        if (r == null) return;
        body = {'step': param, 'data': r};
        break;
      case 'close':
        body = await showForm(context, 'Đóng / hủy gói', [
          F('reasonCode', 'Lý do', type: 'select', required: true, options: s.cat('REASON').map(e).toList()),
          const F('note', 'Ghi chú', type: 'multiline'),
        ], ok: 'Đóng gói');
        break;
      default:
        final ok = await confirm(context, a['label'], 'Xác nhận thực hiện thao tác này cho gói ${b['code']}?');
        if (!ok) return;
    }
    if (body == null || !mounted) return;
    if (param != null && code.startsWith('card-')) body['unit'] = param;
    final r = await run(context, () => Api.I.post('/bids/${b['code']}/actions/$code', body), ok: 'Đã thực hiện: ${a['label']}');
    if (r != null) setState(() => _b = Map<String, dynamic>.from(r));
  }

  List<F> _postFields(String step) {
    final today = isoDate(DateTime.now());
    final money = _see('gdt3-gia');
    switch (step) {
      case '5.2':
        return [const F('rounds', 'Số vòng thương thảo', type: 'num', initial: 1), if (money) const F('agreedPrice', 'Giá chốt (đồng)', type: 'num'), const F('note', 'Ghi chú', type: 'multiline')];
      case '5.3':
        return [const F('contractNo', 'Số hợp đồng', required: true), if (money) const F('contractValue', 'Giá trị hợp đồng (đồng)', type: 'num'),
          F('signedAt', 'Ngày ký', type: 'date', initial: today), if (money) const F('guaranteeAmount', 'Bảo đảm thực hiện (đồng)', type: 'num')];
      case '5.4':
        return [F('handoverAt', 'Ngày bàn giao', type: 'date', initial: today), const F('note', 'Ghi chú', type: 'multiline')];
      case '5.5':
        return [const F('productionStart', 'Bắt đầu sản xuất', type: 'date', required: true), const F('productionEnd', 'Kết thúc sản xuất', type: 'date', required: true),
          const F('deliveries', 'Số đợt giao', type: 'num', initial: 3)];
      case '5.6':
        return [const F('batchesDone', 'Số đợt đã giao', type: 'num'), const F('batchesTotal', 'Tổng số đợt', type: 'num'), const F('note', 'Ghi chú tiến độ', type: 'multiline')];
      case '5.7':
        return [F('acceptanceAt', 'Ngày nghiệm thu', type: 'date', initial: today), const F('certificate', 'Số chứng chỉ chất lượng'), const F('warrantyMonths', 'Bảo hành (tháng)', type: 'num')];
      case '5.8':
        return [if (money) const F('actualCost', 'Chi phí thực tế (đồng)', type: 'num'), const F('lessons', 'Bài học', type: 'multiline', required: true)];
      default:
        return [const F('note', 'Ghi chú', type: 'multiline')];
    }
  }

  Future<Map<String, dynamic>?> _cardResult(Map<String, dynamic> b, String unit) async {
    final cur = (List<Map<String, dynamic>>.from(b['cards'] ?? const [])).firstWhere((c) => c['unit'] == unit, orElse: () => {})['result'] as Map?;
    if (unit == 'rd') {
      final bomText = (cur?['bom'] as List?)?.map((l) => '${l['code']};${l['name']};${l['uom']};${l['qty']}').join('\n');
      final r = await showForm(context, 'Kết quả R&D: bản vẽ và BOM', [
        F('drawing', 'Số bản vẽ', required: true, initial: cur?['drawing']),
        F('weightKg', 'Tổng khối lượng (kg)', type: 'num', initial: cur?['weightKg']),
        F('bom', 'BOM: mỗi dòng "mã;tên vật tư;ĐVT;số lượng"', type: 'multiline', required: true, initial: bomText),
        F('note', 'Ghi chú', type: 'multiline', initial: cur?['note']),
      ]);
      if (r == null) return null;
      final bom = '${r['bom']}'.split('\n').where((l) => l.trim().isNotEmpty).map((l) {
        final p = l.split(';');
        return {'code': p.isNotEmpty ? p[0].trim() : '', 'name': p.length > 1 ? p[1].trim() : '', 'uom': p.length > 2 ? p[2].trim() : '', 'qty': p.length > 3 ? num.tryParse(p[3].trim()) ?? 0 : 0};
      }).toList();
      return {'result': {...r, 'bom': bom}};
    }
    if (unit == 'nm') {
      final r = await showForm(context, 'Kết quả Nhà máy: công suất', [
        F('capacityPerDay', 'Công suất (lồng/ngày)', type: 'num', required: true, initial: cur?['capacityPerDay']),
        F('shifts', 'Số ca', type: 'num', initial: cur?['shifts'] ?? 2),
        F('productionDays', 'Số ngày sản xuất', type: 'num', required: true, initial: cur?['productionDays']),
        F('reserveDays', 'Số ngày dự phòng', type: 'num', initial: cur?['reserveDays']),
        F('note', 'Ghi chú', type: 'multiline', initial: cur?['note']),
      ], intro: 'Công suất × số ngày phải đủ số lượng ${b['quantity'] ?? ''}. Ngày cụ thể chỉ lập ở Sau thầu.');
      return r == null ? null : {'result': r};
    }
    final r = await showForm(context, 'Kết quả Vận tải: phương án', [
      F('trucks', 'Số xe', type: 'num', required: true, initial: cur?['trucks']),
      F('trips', 'Tổng số chuyến', type: 'num', required: true, initial: cur?['trips']),
      F('km', 'Quãng đường (km)', type: 'num', initial: cur?['km']),
      F('transportDays', 'Số ngày vận chuyển', type: 'num', initial: cur?['transportDays']),
      F('note', 'Ghi chú (loại xe, tuyến)', type: 'multiline', initial: cur?['note']),
    ]);
    return r == null ? null : {'result': r};
  }
}

/// Panel Trao doi · Nhat ky
class _ChatAndLog extends StatefulWidget {
  final String code;
  final GlobalKey anchor;
  const _ChatAndLog({required this.code, required this.anchor});
  @override
  State<_ChatAndLog> createState() => _ChatAndLogState();
}

class _ChatAndLogState extends State<_ChatAndLog> {
  List<dynamic> _chat = [], _log = [];
  final _ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.I.get('/bids/${widget.code}/comments');
      final l = await Api.I.get('/bids/${widget.code}/activity');
      if (mounted) {
        setState(() {
          _chat = c as List;
          _log = l as List;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      anchor: widget.anchor,
      title: 'Trao đổi · Nhật ký',
      child: DefaultTabController(
        length: 2,
        child: Column(children: [
          const TabBar(tabs: [Tab(text: 'Trao đổi'), Tab(text: 'Nhật ký')]),
          SizedBox(
            height: 320,
            child: TabBarView(children: [
              Column(children: [
                Expanded(
                  child: _chat.isEmpty
                      ? const EmptyView('Chưa có trao đổi', icon: Icons.chat_bubble_outline)
                      : ListView(children: [
                          for (final m in _chat)
                            ListTile(dense: true, title: Text('${m['author']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${m['text']}\n${fmtDateTime(m['createdAt'])}')),
                        ]),
                ),
                Row(children: [
                  Expanded(child: TextField(controller: _ctl, decoration: const InputDecoration(hintText: 'Nhập trao đổi...'))),
                  IconButton(
                    icon: const Icon(Icons.send, color: AppColors.primary),
                    onPressed: () async {
                      if (_ctl.text.trim().isEmpty) return;
                      final r = await run(context, () => Api.I.post('/bids/${widget.code}/comments', {'text': _ctl.text.trim()}));
                      if (r != null) {
                        _ctl.clear();
                        setState(() => _chat = r as List);
                      }
                    },
                  ),
                ]),
              ]),
              ListView(children: [
                for (final a in _log)
                  ListTile(dense: true, title: Text('${a['action']}${a['detail'] != null ? ' · ${a['detail']}' : ''}'), subtitle: Text('${a['actor'] ?? 'Hệ thống'} · ${fmtDateTime(a['at'])}')),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
