import '../core/i18n.dart';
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
              tooltip: 'Mục lục'.tr,
              onSelected: _scrollTo,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'tongquan', child: Text('Tổng quan'.tr)),
                if (_see('ke-hoach')) PopupMenuItem(value: 'ke-hoach', child: Text('Kế hoạch và phân công'.tr)),
                PopupMenuItem(value: 'gdt1', child: Text('GĐT1 · Tiếp nhận HSMT'.tr)),
                PopupMenuItem(value: 'gdt2', child: Text('GĐT2 · Bóc tách'.tr)),
                PopupMenuItem(value: 'gdt3', child: Text('GĐT3 · Lập HSDT'.tr)),
                PopupMenuItem(value: 'gdt4', child: Text('GĐT4 · Duyệt và nộp'.tr)),
                if (b['status'] == 'TRUNG') PopupMenuItem(value: 'gdt5', child: Text('GĐT5 · Sau thầu'.tr)),
                PopupMenuItem(value: 'files', child: Text('Tệp'.tr)),
                PopupMenuItem(value: 'chat', child: Text('Trao đổi · Nhật ký'.tr)),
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
        Text('${b['name']}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.navy)),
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
        if (v['todo'] != null && '${v['todo']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(trf('Việc tiếp theo: {0}', [v['todo']]), style: const TextStyle(color: AppColors.text2))),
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
      title: 'Tổng quan'.tr,
      actions: [if (canEdit) IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Sửa thông tin'.tr, onPressed: () => _editInfo(b))],
      child: Column(children: [
        KV('Mã gói'.tr, '${b['code']}'),
        KV('Chủ đầu tư'.tr, b['investor']),
        KV('Hình thức'.tr, b['method']),
        KV('Vùng nuôi'.tr, b['region']),
        KV('Cấu hình'.tr, '${b['product'] ?? '—'} · ${'SL'.tr} ${b['quantity'] ?? '—'}'),
        KV('Giá trị dự kiến'.tr, null, child: _see('gdt3-gia') ? Text(fmtMoney(b['estValue'])) : const Restricted()),
        KV('Hạn nộp thầu'.tr, fmtDate(b['submitDeadline'])),
        KV('Hạn giai đoạn'.tr, b['flag'] == null ? fmtDate(b['stageDue']) : '${fmtDate(b['stageDue'])} · ${b['flag']['label']}'),
        KV('Người phụ trách'.tr, '${b['owner'] ?? '—'} · ${b['department'] ?? ''}'),
        KV('Kết quả'.tr, '${b['result']}${b['reason'] != null ? ' · ${b['reason']}' : ''}'),
        KV('Tạo bởi'.tr, '${b['createdBy'] ?? '—'} · ${fmtDate(b['createdAt'])}'),
        if ((b['restricted'] as List).isNotEmpty)
          Padding(padding: EdgeInsets.only(top: 6), child: Restricted('Một số khu bị giới hạn theo quyền của vai bạn'.tr)),
      ]),
    );
  }

  Future<void> _editInfo(Map<String, dynamic> b) async {
    final s = context.read<Session>();
    MapEntry<String, String> e(Map m) => MapEntry('${m['code']}', '${m['name']}');
    final r = await showForm(context, 'Sửa thông tin gói'.tr, [
      F('name', 'Tên gói'.tr, required: true, initial: b['name'], type: 'multiline'),
      F('quantity', 'Số lượng'.tr, type: 'num', initial: b['quantity']),
      F('investorCode', 'Chủ đầu tư'.tr, type: 'select', options: s.cat('INVESTOR').map(e).toList(), initial: b['investorCode']),
      F('methodCode', 'Hình thức'.tr, type: 'select', options: s.cat('METHOD').map(e).toList(), initial: b['methodCode']),
      F('regionCode', 'Vùng nuôi'.tr, type: 'select', options: s.cat('REGION').map(e).toList(), initial: b['regionCode']),
      F('submitDeadline', 'Hạn nộp thầu'.tr, type: 'date', initial: b['submitDeadline']),
      if (_edit('gdt3-gia')) F('estValue', 'Giá trị dự kiến (đồng)'.tr, type: 'num', initial: b['estValue']),
    ]);
    if (r == null || !mounted) return;
    final ok = await run(context, () => Api.I.put('/bids/${b['code']}', r), ok: 'Đã cập nhật'.tr);
    if (ok != null) _load();
  }

  // ======================================================== ke hoach
  Widget _planSection(Map<String, dynamic> b) {
    final p = Map<String, dynamic>.from(b['plan']);
    final sum = Map<String, dynamic>.from(p['summary']);
    final tasks = List<Map<String, dynamic>>.from(p['tasks']);
    final names = {0: 'GĐT0 · Khởi tạo'.tr, 1: 'GĐT1'.tr, 2: 'GĐT2'.tr, 3: 'GĐT3'.tr, 4: 'GĐT4'.tr, 9: 'Mua hàng PR'.tr};
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final t in tasks) {
      groups.putIfAbsent((t['stage'] as num).toInt(), () => []).add(t);
    }
    return SectionCard(
      anchor: _k('ke-hoach'),
      title: 'Kế hoạch và phân công'.tr,
      subtitle: sum['confirmed'] == true ? 'Trưởng ban đã xác nhận phân công'.tr : 'Chờ Trưởng ban xác nhận phân công'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LinearProgressIndicator(value: ((sum['percent'] ?? 0) as num) / 100, minHeight: 8, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          Badge2(trf('{0}% · {1}/{2} việc', [sum['percent'], sum['done'], sum['total']]), tone: 'info'),
          if ((sum['late'] as num) > 0) Badge2(trf('{0} trễ', [sum['late']]), tone: 'danger'),
          if ((sum['blocked'] as num) > 0) Badge2(trf('{0} bị chặn', [sum['blocked']]), tone: 'danger'),
          if (sum['slackDays'] != null)
            Badge2((sum['slackDays'] as num) >= 0 ? trf('Dự báo dư {0} ngày', [sum['slackDays']]) : trf('Dự báo trễ {0} ngày', [-(sum['slackDays'] as num)]),
                tone: (sum['slackDays'] as num) >= 0 ? 'success' : 'danger'),
        ]),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(trf('Xem {0} việc', [tasks.length])),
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
    final st = {
      'READY': ['Đến lượt'.tr, 'info'], 'WAITING': ['Chờ'.tr, ''], 'LATE': ['Trễ'.tr, 'danger'], 'LATE_WAITING': ['Trễ'.tr, 'danger'],
      'BLOCKED': ['Bị chặn'.tr, 'danger'], 'DONE': ['Xong'.tr, 'success'], 'SKIPPED': ['Bỏ qua'.tr, ''],
    };
    final x = st[t['state']] ?? ['${t['state']}', ''];
    final me = context.read<Session>().me?['id'];
    final canUpdate = _edit('ke-hoach') || (!kApprovalOnly && t['assigneeId'] == me);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text('${t['code']} · ${t['name']}'),
      subtitle: Text(trf('{0} · Hạn {1}{2}', [t['assigneeName'] ?? '(chưa giao)', fmtDate(t['dueDate']), t['note'] != null ? ' · ${t['note']}' : ''])),
      trailing: Badge2(x[0], tone: x[1]),
      onTap: !canUpdate || t['status'] == 'DONE' || t['status'] == 'SKIPPED'
          ? null
          : () async {
              final r = await showForm(context, trf('Cập nhật việc {0}', [t['code']]), [
                F('status', 'Trạng thái'.tr, type: 'select', required: true, initial: t['status'], options: [
                  MapEntry('TODO', 'Chưa bắt đầu'.tr), MapEntry('DOING', 'Đang làm'.tr), MapEntry('DONE', 'Xong'.tr), MapEntry('BLOCKED', 'Bị chặn (ghi lý do)'.tr),
                ]),
                F('note', 'Ghi chú / lý do bị chặn'.tr, type: 'multiline', initial: t['note']),
              ]);
              if (r == null || !mounted) return;
              final ok = await run(context, () => Api.I.patch('/bids/${b['code']}/tasks/${t['id']}', r), ok: 'Đã cập nhật việc'.tr);
              if (ok != null) _load();
            },
    );
  }

  // ======================================================== GĐT1
  Widget _gdt1(Map<String, dynamic> b) {
    if (!_see('gdt1')) return SectionCard(anchor: _k('gdt1'), title: 'GĐT1 · Tiếp nhận HSMT'.tr, child: const Restricted());
    final sc = b['screening'] as Map?;
    return SectionCard(
      anchor: _k('gdt1'),
      title: 'GĐT1 · Tiếp nhận HSMT'.tr,
      subtitle: 'HSMT, đánh giá sơ bộ, quyết định tham gia'.tr,
      child: sc == null
          ? Text('Chưa có phiếu đánh giá sơ bộ'.tr, style: TextStyle(color: AppColors.text2))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(trf('Điểm sơ bộ: {0}/100', [sc['score']]), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Badge2('${sc['recommend']}'.tr, tone: sc['recommend'] == 'Nên tham gia' ? 'success' : sc['recommend'] == 'Cân nhắc' ? 'warning' : 'danger'),
              ]),
              if ((sc['mustFail'] as List?)?.isNotEmpty == true) Text(trf('Không đạt bắt buộc: {0}', [(sc['mustFail'] as List).join('; ')]), style: const TextStyle(color: AppColors.danger)),
              if (sc['legal'] != null) KV('Điều khoản pháp lý'.tr, '${sc['legal']}'),
              if (sc['warrantyMonths'] != null) KV('Bảo hành'.tr, trf('{0} tháng', [sc['warrantyMonths']])),
              if (sc['note'] != null) KV('Ghi chú'.tr, '${sc['note']}'),
              KV('Người đánh giá'.tr, '${sc['by'] ?? ''}'),
            ]),
    );
  }

  // ======================================================== GĐT2
  Widget _gdt2(Map<String, dynamic> b) {
    final cards = List<Map<String, dynamic>>.from(b['cards'] ?? const []);
    final labels = {
      'drawing': 'Bản vẽ'.tr, 'weightKg': 'Khối lượng (kg)'.tr, 'capacityPerDay': 'Công suất (lồng/ngày)'.tr, 'shifts': 'Số ca'.tr,
      'productionDays': 'Số ngày sản xuất'.tr, 'reserveDays': 'Dự phòng (ngày)'.tr, 'trucks': 'Số xe'.tr, 'trips': 'Số chuyến'.tr, 'km': 'Quãng đường (km)'.tr,
      'transportDays': 'Số ngày vận chuyển'.tr, 'note': 'Ghi chú'.tr,
    };
    final st = {'CHUA': ['Chưa gửi yêu cầu'.tr, ''], 'DANG': ['Đang làm'.tr, 'info'], 'CHO': ['Chờ chốt'.tr, 'warning'], 'CHOT': ['Đã chốt'.tr, 'success']};
    return SectionCard(
      anchor: _k('gdt2'),
      title: 'GĐT2 · Bóc tách kỹ thuật'.tr,
      subtitle: 'R&D (bản vẽ, BOM) · Nhà máy (công suất, số ngày) · Vận tải (xe, chuyến)'.tr,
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
                Expanded(child: Text(trf('Thẻ {0}', [c['unitName']]), style: const TextStyle(fontWeight: FontWeight.w700))),
                Badge2(st[c['status']]![0], tone: st[c['status']]![1]),
              ]),
              if (c['assignee'] != null) Text(trf('Người làm: {0} · Hạn {1}', [c['assignee'], fmtDate(c['dueDate'])]), style: const TextStyle(fontSize: 12, color: AppColors.text2)),
              if (c['result'] is Map) ...[
                const SizedBox(height: 6),
                for (final e in (c['result'] as Map).entries)
                  if (e.key != 'bom') KV(labels[e.key] ?? '${e.key}', '${e.value}'),
                if ((c['result'] as Map)['bom'] is List)
                  SimpleTable(
                    headers: ['Mã'.tr, 'Vật tư'.tr, 'ĐVT'.tr, 'SL'],
                    numeric: const [false, false, false, true],
                    rows: [for (final l in (c['result'] as Map)['bom'] as List) ['${l['code'] ?? ''}', '${l['name'] ?? ''}', '${l['uom'] ?? ''}', fmtNum(l['qty'])]],
                  ),
              ],
              if (c['note'] != null && c['result'] is! Map) Text(trf('Ghi chú: {0}', [c['note']]), style: const TextStyle(fontSize: 12)),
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
      title: 'GĐT3 · Lập HSDT'.tr,
      subtitle: 'Năng lực · Kỹ thuật · Giá · Hiệu quả kinh doanh (nội bộ)'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KV('Năng lực'.tr, null, child: _see('gdt3-nl') ? Text(_edit('gdt3-nl') ? 'Được sửa · tải tệp ở mục Tệp'.tr : 'Chỉ xem'.tr) : const Restricted()),
        KV('Kỹ thuật'.tr, null, child: _see('gdt3-kt') ? Text(_edit('gdt3-kt') ? 'Được sửa · tải tệp ở mục Tệp'.tr : 'Chỉ xem'.tr) : const Restricted()),
        const Divider(),
        Container(key: _k('gdt3-gia')),
        Row(children: [
          Expanded(child: Text('Bảng giá dự thầu'.tr, style: TextStyle(fontWeight: FontWeight.w700))),
          if (_edit('gdt3-gia') && (b['stage'] == 3 || b['subStatus'] == 'g4-tra') && price?['locked'] != true)
            TextButton.icon(
              icon: const Icon(Icons.edit, size: 16),
              label: Text('Lập / sửa giá'.tr),
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PriceEditor(code: '${b['code']}', price: price)));
                if (ok == true) _load();
              },
            ),
        ]),
        if (!_see('gdt3-gia'))
          const Restricted()
        else if (price == null)
          Text('Chưa lập bảng giá'.tr, style: TextStyle(color: AppColors.text2))
        else ...[
          Wrap(spacing: 8, children: [
            Text(trf('Tổng: {0}', [fmtMoney(price['total'])]), style: const TextStyle(fontWeight: FontWeight.w700)),
            Badge2(trf('Phiên bản {0}', [price['version']]), tone: 'info'),
            Badge2(price['locked'] == true ? 'Đã chốt'.tr : 'Nháp'.tr, tone: price['locked'] == true ? 'success' : 'warning'),
          ]),
          SimpleTable(
            headers: ['Hạng mục'.tr, 'ĐVT'.tr, 'SL', 'Đơn giá'.tr, 'Thành tiền'.tr],
            numeric: const [false, false, true, true, true],
            rows: [for (final i in price['items'] as List) ['${i['name']}', '${i['unit'] ?? ''}', fmtNum(i['qty']), fmtNum(i['unitPrice']), fmtNum(i['amount'])]],
          ),
        ],
        const Divider(),
        Container(key: _k('gdt3-hq')),
        Row(children: [
          Expanded(child: Text('Hiệu quả kinh doanh (nội bộ)'.tr, style: TextStyle(fontWeight: FontWeight.w700))),
          if (_edit('gdt3-hq') && (b['stage'] == 3 || b['subStatus'] == 'g4-tra'))
            TextButton.icon(
              icon: const Icon(Icons.edit, size: 16),
              label: Text('Lập chi phí'.tr),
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
    final st = {'CHUA': ['Chưa lập'.tr, ''], 'DANG': ['Đang lập'.tr, 'info'], 'CHO': ['Chờ xác nhận'.tr, 'warning'], 'XACNHAN': ['Đã xác nhận'.tr, 'success'], 'HET_HIEU_LUC': ['Hết hiệu lực (giá đã đổi)'.tr, 'danger']};
    final level = c['level'];
    final rows = List<Map<String, dynamic>>.from(hq['rows']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        Badge2(st[hq['status']]?[0] ?? '${hq['status']}', tone: st[hq['status']]?[1]),
        if (rows.isNotEmpty) Badge2(trf('Biên {0}% · {1}', [c['margin'], c['levelLabel']]), tone: level == 'DAT' ? 'success' : level == 'SAT' ? 'warning' : 'danger'),
        Text(trf('Ngưỡng {0}%', [hq['threshold']['min']]), style: const TextStyle(fontSize: 12, color: AppColors.text2)),
      ]),
      if (rows.isNotEmpty) ...[
        KV(trf('Giá ({0})', [hq['priceSource']]), fmtMoney(c['price'])),
        KV('Tổng chi phí'.tr, fmtMoney(c['totalCost'])),
        KV('Lợi nhuận'.tr, fmtMoney(c['profit'])),
        KV('Giá sàn'.tr, fmtMoney(c['floor'])),
        SimpleTable(
          headers: ['Nhóm'.tr, 'Hạng mục'.tr, 'Thành tiền'.tr],
          numeric: const [false, false, true],
          rows: [for (final r in rows) ['${r['group']}', '${r['name'] ?? ''}', fmtNum(r['amount'])]],
        ),
      ],
      if (hq['explanation'] != null) KV('Giải trình'.tr, '${hq['explanation']}'),
      if (hq['confirmedBy'] != null) KV('Xác nhận'.tr, '${hq['confirmedBy']} · ${fmtDateTime(hq['confirmedAt'])}'),
    ]);
  }

  // ======================================================== GĐT4
  Widget _gdt4(Map<String, dynamic> b) {
    if (!_see('gdt4')) return SectionCard(anchor: _k('gdt4'), title: 'GĐT4 · Duyệt và nộp'.tr, child: const Restricted());
    final aps = List<Map<String, dynamic>>.from(b['approvals'] ?? const []);
    final res = b['bidResult'] as Map?;
    final an = b['analysis'] as Map?;
    final st = {'WAITING': ['Chưa tới'.tr, ''], 'PENDING': ['Đang chờ'.tr, 'warning'], 'APPROVED': ['Đã duyệt'.tr, 'success'], 'RETURNED': ['Trả lại'.tr, 'danger'], 'SKIPPED': ['Bỏ qua'.tr, '']};
    return SectionCard(
      anchor: _k('gdt4'),
      title: 'GĐT4 · Duyệt và nộp'.tr,
      subtitle: 'Chuỗi duyệt theo giá trị: cấp 2 Trưởng ban · cấp 3 Giám đốc · cấp 4 Chủ tịch'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (aps.isEmpty) Text('Chưa trình duyệt'.tr, style: TextStyle(color: AppColors.text2)),
        for (final a in aps)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, backgroundColor: Tone.of(st[a['status']]![1]).bg, child: Text('${a['level']}', style: TextStyle(color: Tone.of(st[a['status']]![1]).fg))),
            title: Text(trf('Vòng {0} · Cấp {1} · {2}', [a['round'], a['level'], a['approverRoleName']])),
            subtitle: Text([if (a['approver'] != null) '${a['approver']}', if (a['actedAt'] != null) fmtDateTime(a['actedAt']), if (a['comment'] != null) '"${a['comment']}"'].join(' · ')),
            trailing: Badge2(st[a['status']]![0], tone: st[a['status']]![1]),
          ),
        if (res != null) ...[
          const Divider(),
          if (res['submittedAt'] != null) KV('Đã nộp'.tr, '${fmtDate(res['submittedAt'])} · ${res['channel'] ?? ''}'),
          if (res['win'] != null) KV('Kết quả'.tr, res['win'] == true ? 'Trúng thầu'.tr : 'Không trúng'.tr),
          if (res['winPrice'] != null) KV('Giá trúng'.tr, res['winPrice'] is num ? fmtMoney(res['winPrice']) : '${res['winPrice']}'),
        ],
        if (an != null) ...[
          const Divider(),
          Text('Phân tích sau thầu'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
          KV('Lý do'.tr, '${an['reason'] ?? '—'}'),
          KV('Nhà thầu trúng'.tr, '${an['rivalName'] ?? '—'}'),
          KV('Giá nhà thầu trúng'.tr, an['rivalPrice'] is num ? fmtMoney(an['rivalPrice']) : '${an['rivalPrice'] ?? '—'}'),
          KV('Bài học'.tr, '${an['lessons'] ?? '—'}'),
        ],
      ]),
    );
  }

  // ======================================================== GĐT5
  Widget _gdt5(Map<String, dynamic> b) {
    final steps = List<Map<String, dynamic>>.from(b['postSteps'] ?? const []);
    final labels = {
      'resultDate': 'Ngày có kết quả'.tr, 'winPrice': 'Giá trúng'.tr, 'rounds': 'Số vòng thương thảo'.tr, 'agreedPrice': 'Giá chốt'.tr, 'contractNo': 'Số hợp đồng'.tr,
      'contractValue': 'Giá trị hợp đồng'.tr, 'signedAt': 'Ngày ký'.tr, 'guaranteeAmount': 'Bảo đảm thực hiện'.tr, 'handoverAt': 'Ngày bàn giao'.tr,
      'productionStart': 'Bắt đầu sản xuất'.tr, 'productionEnd': 'Kết thúc sản xuất'.tr, 'deliveries': 'Số đợt giao'.tr, 'batchesDone': 'Đợt đã giao'.tr,
      'batchesTotal': 'Tổng đợt'.tr, 'acceptanceAt': 'Ngày nghiệm thu'.tr, 'certificate': 'Chứng chỉ'.tr, 'warrantyMonths': 'Bảo hành (tháng)'.tr,
      'actualCost': 'Chi phí thực tế'.tr, 'lessons': 'Bài học'.tr, 'note': 'Ghi chú'.tr,
    };
    // Nhieu buoc chung 1 khu (vd 5.1-5.3 cung gdt5-hd): chi gan moc cuon cho buoc dau cua moi khu,
    // gan trung GlobalKey lam ca khu GĐT5 khong dung duoc
    final anchored = <String>{};
    return SectionCard(
      anchor: _k('gdt5'),
      title: 'GĐT5 · Sau thầu (8 bước)'.tr,
      child: Column(children: [
        for (final s in steps)
          ExpansionTile(
            key: anchored.add('${s['area']}') ? _k('${s['area']}') : ValueKey('step-${s['code']}'),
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
                Text('Chưa thực hiện'.tr, style: TextStyle(color: AppColors.text2)),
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
      title: 'Tệp của gói'.tr,
      subtitle: 'Chỉ hiện tệp ở khu bạn được xem'.tr,
      actions: [if (!kApprovalOnly && areas.isNotEmpty) IconButton(icon: const Icon(Icons.upload_file), tooltip: 'Tải tệp lên'.tr, onPressed: () => _upload(b, areas))],
      child: files.isEmpty
          ? Text('Chưa có tệp'.tr, style: TextStyle(color: AppColors.text2))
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
    final area = await showForm(context, 'Tải tệp lên'.tr, [
      F('area', 'Khu', type: 'select', required: true, options: [for (final a in areas) MapEntry(a, a)], initial: areas.contains('gdt1') ? 'gdt1' : areas.first),
    ], ok: 'Chọn tệp'.tr);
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
      if (r.statusCode >= 300) throw ApiError(r.statusCode, trf('Tải lên thất bại ({0})', [r.statusCode]));
    }, ok: trf('Đã tải lên {0}', [f.name]));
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
        final r = await showForm(context, 'Phiếu đánh giá sơ bộ'.tr, [
          for (final i in items) F('${i['id']}', trf('{0} ({1} điểm{2})', [i['text'], i['w'], i['must'] == true ? ', bắt buộc' : '']), type: 'bool'),
          F('legal', 'Điều khoản pháp lý, thông tin chung'.tr, type: 'multiline'),
          F('warrantyMonths', 'Thời hạn bảo hành yêu cầu (tháng)'.tr, type: 'num'),
          F('note', 'Ghi chú (QCĐP, hạt nhựa HDPE PE100 MFI...)'.tr, type: 'multiline'),
        ], intro: 'Đánh dấu các tiêu chí đạt; hệ thống tính điểm và khuyến nghị.'.tr);
        if (r == null) return;
        body = {'answers': {for (final i in items) '${i['id']}': r['${i['id']}'] == true}, 'legal': r['legal'], 'warrantyMonths': r['warrantyMonths'], 'note': r['note']};
        break;
      case 'decide':
        body = await showForm(context, 'Quyết định tham gia'.tr, [
          F('participate', 'Tham gia gói thầu này'.tr, type: 'bool', initial: true),
          F('reasonCode', 'Lý do nếu không tham gia'.tr, type: 'select', options: s.cat('REASON').map(e).toList()),
          F('note', 'Ghi chú'.tr, type: 'multiline'),
        ]);
        break;
      case 'card-request':
        final users = List<Map<String, dynamic>>.from(await Api.I.get('/lookup/users', {'role': param}));
        if (!mounted) return;
        body = await showForm(context, a['label'], [
          F('assigneeId', 'Người nhận'.tr, type: 'select', options: [for (final u in users) MapEntry('${u['id']}', '${u['fullName']}')], initial: users.isEmpty ? null : '${users.first['id']}'),
          F('dueDate', 'Hạn trả kết quả'.tr, type: 'date'),
          F('note', 'Yêu cầu / ghi chú'.tr, type: 'multiline'),
        ]);
        break;
      case 'card-submit':
        body = await _cardResult(b, param!);
        break;
      case 'card-reopen':
      case 'return-hq':
      case 'return':
        final t = await promptText(context, a['label'], label: 'Lý do / ý kiến'.tr, required: true);
        if (t == null) return;
        body = {'note': t, 'comment': t};
        break;
      case 'approve':
        final t = await promptText(context, a['label'], label: 'Ý kiến (không bắt buộc)'.tr);
        if (t == null) return;
        body = {'comment': t.isEmpty ? null : t};
        break;
      case 'confirm-hq':
        final hq = b['hq'] as Map?;
        final below = hq?['calc']?['level'] == 'DUOI';
        final t = await promptText(context, a['label'], label: below ? 'Giải trình (biên dưới ngưỡng, bắt buộc)'.tr : 'Giải trình / ghi chú'.tr, required: below, initial: hq?['explanation']);
        if (t == null) return;
        body = {'explanation': t};
        break;
      case 'record-submission':
        body = await showForm(context, a['label'], [
          F('submittedAt', 'Ngày nộp'.tr, type: 'date', initial: isoDate(DateTime.now())),
          F('channel', 'Hình thức nộp'.tr, initial: 'Hệ thống mạng đấu thầu quốc gia'.tr),
          F('note', 'Ghi chú'.tr, type: 'multiline'),
        ]);
        break;
      case 'record-result':
        body = await showForm(context, a['label'], [
          F('win', 'Trúng thầu'.tr, type: 'bool'),
          F('resultDate', 'Ngày có kết quả'.tr, type: 'date', initial: isoDate(DateTime.now())),
          if (_see('gdt3-gia')) F('winPrice', 'Giá trúng thầu (đồng)'.tr, type: 'num'),
          F('note', 'Ghi chú'.tr, type: 'multiline'),
        ]);
        break;
      case 'analysis':
        body = await showForm(context, a['label'], [
          F('reasonCode', 'Lý do không trúng'.tr, type: 'select', required: true, options: s.cat('REASON').map(e).toList()),
          F('rivalName', 'Nhà thầu trúng'.tr),
          if (_see('gdt3-gia')) F('rivalPrice', 'Giá nhà thầu trúng (đồng)'.tr, type: 'num'),
          F('techScore', 'Điểm kỹ thuật'.tr),
          F('lessons', 'Bài học'.tr, type: 'multiline', required: true),
        ]);
        break;
      case 'post-step':
        final r = await showForm(context, a['label'], _postFields(param!));
        if (r == null) return;
        body = {'step': param, 'data': r};
        break;
      case 'close':
        body = await showForm(context, 'Đóng / hủy gói'.tr, [
          F('reasonCode', 'Lý do'.tr, type: 'select', required: true, options: s.cat('REASON').map(e).toList()),
          F('note', 'Ghi chú'.tr, type: 'multiline'),
        ], ok: 'Đóng gói'.tr);
        break;
      default:
        final ok = await confirm(context, a['label'], trf('Xác nhận thực hiện thao tác này cho gói {0}?', [b['code']]));
        if (!ok) return;
    }
    if (body == null || !mounted) return;
    if (param != null && code.startsWith('card-')) body['unit'] = param;
    final r = await run(context, () => Api.I.post('/bids/${b['code']}/actions/$code', body), ok: trf('Đã thực hiện: {0}', [a['label']]));
    if (r != null) setState(() => _b = Map<String, dynamic>.from(r));
  }

  List<F> _postFields(String step) {
    final today = isoDate(DateTime.now());
    final money = _see('gdt3-gia');
    switch (step) {
      case '5.2':
        return [F('rounds', 'Số vòng thương thảo'.tr, type: 'num', initial: 1), if (money) F('agreedPrice', 'Giá chốt (đồng)'.tr, type: 'num'), F('note', 'Ghi chú'.tr, type: 'multiline')];
      case '5.3':
        return [F('contractNo', 'Số hợp đồng'.tr, required: true), if (money) F('contractValue', 'Giá trị hợp đồng (đồng)'.tr, type: 'num'),
          F('signedAt', 'Ngày ký'.tr, type: 'date', initial: today), if (money) F('guaranteeAmount', 'Bảo đảm thực hiện (đồng)'.tr, type: 'num')];
      case '5.4':
        return [F('handoverAt', 'Ngày bàn giao'.tr, type: 'date', initial: today), F('note', 'Ghi chú'.tr, type: 'multiline')];
      case '5.5':
        return [F('productionStart', 'Bắt đầu sản xuất'.tr, type: 'date', required: true), F('productionEnd', 'Kết thúc sản xuất'.tr, type: 'date', required: true),
          F('deliveries', 'Số đợt giao'.tr, type: 'num', initial: 3)];
      case '5.6':
        return [F('batchesDone', 'Số đợt đã giao'.tr, type: 'num'), F('batchesTotal', 'Tổng số đợt'.tr, type: 'num'), F('note', 'Ghi chú tiến độ'.tr, type: 'multiline')];
      case '5.7':
        return [F('acceptanceAt', 'Ngày nghiệm thu'.tr, type: 'date', initial: today), F('certificate', 'Số chứng chỉ chất lượng'.tr), F('warrantyMonths', 'Bảo hành (tháng)'.tr, type: 'num')];
      case '5.8':
        return [if (money) F('actualCost', 'Chi phí thực tế (đồng)'.tr, type: 'num'), F('lessons', 'Bài học'.tr, type: 'multiline', required: true)];
      default:
        return [F('note', 'Ghi chú'.tr, type: 'multiline')];
    }
  }

  Future<Map<String, dynamic>?> _cardResult(Map<String, dynamic> b, String unit) async {
    final cur = (List<Map<String, dynamic>>.from(b['cards'] ?? const [])).firstWhere((c) => c['unit'] == unit, orElse: () => {})['result'] as Map?;
    if (unit == 'rd') {
      final bomText = (cur?['bom'] as List?)?.map((l) => '${l['code']};${l['name']};${l['uom']};${l['qty']}').join('\n');
      final r = await showForm(context, 'Kết quả R&D: bản vẽ và BOM'.tr, [
        F('drawing', 'Số bản vẽ'.tr, required: true, initial: cur?['drawing']),
        F('weightKg', 'Tổng khối lượng (kg)'.tr, type: 'num', initial: cur?['weightKg']),
        F('bom', 'BOM: mỗi dòng "mã;tên vật tư;ĐVT;số lượng"'.tr, type: 'multiline', required: true, initial: bomText),
        F('note', 'Ghi chú'.tr, type: 'multiline', initial: cur?['note']),
      ]);
      if (r == null) return null;
      final bom = '${r['bom']}'.split('\n').where((l) => l.trim().isNotEmpty).map((l) {
        final p = l.split(';');
        return {'code': p.isNotEmpty ? p[0].trim() : '', 'name': p.length > 1 ? p[1].trim() : '', 'uom': p.length > 2 ? p[2].trim() : '', 'qty': p.length > 3 ? num.tryParse(p[3].trim()) ?? 0 : 0};
      }).toList();
      return {'result': {...r, 'bom': bom}};
    }
    if (unit == 'nm') {
      final r = await showForm(context, 'Kết quả Nhà máy: công suất'.tr, [
        F('capacityPerDay', 'Công suất (lồng/ngày)'.tr, type: 'num', required: true, initial: cur?['capacityPerDay']),
        F('shifts', 'Số ca'.tr, type: 'num', initial: cur?['shifts'] ?? 2),
        F('productionDays', 'Số ngày sản xuất'.tr, type: 'num', required: true, initial: cur?['productionDays']),
        F('reserveDays', 'Số ngày dự phòng'.tr, type: 'num', initial: cur?['reserveDays']),
        F('note', 'Ghi chú'.tr, type: 'multiline', initial: cur?['note']),
      ], intro: trf('Công suất × số ngày phải đủ số lượng {0}. Ngày cụ thể chỉ lập ở Sau thầu.', [b['quantity'] ?? '']));
      return r == null ? null : {'result': r};
    }
    final r = await showForm(context, 'Kết quả Vận tải: phương án'.tr, [
      F('trucks', 'Số xe'.tr, type: 'num', required: true, initial: cur?['trucks']),
      F('trips', 'Tổng số chuyến'.tr, type: 'num', required: true, initial: cur?['trips']),
      F('km', 'Quãng đường (km)'.tr, type: 'num', initial: cur?['km']),
      F('transportDays', 'Số ngày vận chuyển'.tr, type: 'num', initial: cur?['transportDays']),
      F('note', 'Ghi chú (loại xe, tuyến)'.tr, type: 'multiline', initial: cur?['note']),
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
      title: 'Trao đổi · Nhật ký'.tr,
      child: DefaultTabController(
        length: 2,
        child: Column(children: [
          TabBar(tabs: [Tab(text: 'Trao đổi'.tr), Tab(text: 'Nhật ký'.tr)]),
          SizedBox(
            height: 320,
            child: TabBarView(children: [
              Column(children: [
                Expanded(
                  child: _chat.isEmpty
                      ? EmptyView('Chưa có trao đổi'.tr, icon: Icons.chat_bubble_outline)
                      : ListView(children: [
                          for (final m in _chat)
                            ListTile(dense: true, title: Text('${m['author']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${m['text']}\n${fmtDateTime(m['createdAt'])}')),
                        ]),
                ),
                Row(children: [
                  Expanded(child: TextField(controller: _ctl, decoration: InputDecoration(hintText: 'Nhập trao đổi...'.tr))),
                  IconButton(
                    icon: Icon(Icons.send, color: AppColors.primary),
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
                  ListTile(dense: true, title: Text('${a['action']}${a['detail'] != null ? ' · ${a['detail']}' : ''}'), subtitle: Text('${a['actor'] ?? 'Hệ thống'.tr} · ${fmtDateTime(a['at'])}')),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
