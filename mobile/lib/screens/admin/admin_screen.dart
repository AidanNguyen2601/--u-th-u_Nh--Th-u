import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/common.dart';
import '../../widgets/forms.dart';

/// P10-P13 Quan tri (chi Quan tri IT): nguoi dung, vai + vung du lieu, ma tran quyen chuc nang, quyen bao cao, nhat ky
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 5,
      child: Column(children: [
        Material(
          color: Colors.white,
          child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'Người dùng'),
            Tab(text: 'Vai và vùng dữ liệu'),
            Tab(text: 'Quyền chức năng'),
            Tab(text: 'Quyền báo cáo'),
            Tab(text: 'Nhật ký'),
          ]),
        ),
        Expanded(child: TabBarView(children: [_Users(), _Roles(), _Matrix(), _ReportMatrix(), _Audit()])),
      ]),
    );
  }
}

const _statusName = {'ACTIVE': ['Hoạt động', 'success'], 'LOCKED': ['Bị khóa', 'danger'], 'INACTIVE': ['Ngừng', '']};

// ============================================================ Nguoi dung
class _Users extends StatefulWidget {
  const _Users();
  @override
  State<_Users> createState() => _UsersState();
}

class _UsersState extends State<_Users> {
  Key _k = UniqueKey();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(null), icon: const Icon(Icons.person_add), label: const Text('Tạo tài khoản')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tìm theo tên, tên đăng nhập, email'),
            onSubmitted: (v) => setState(() { _q = v; _k = UniqueKey(); }),
          ),
        ),
        Expanded(
          child: AsyncView<dynamic>(
            key: _k,
            load: () => Api.I.get('/admin/users', {'q': _q}),
            builder: (c, d, _) {
              final l = List<Map<String, dynamic>>.from(d);
              return ListView(padding: const EdgeInsets.only(bottom: 80), children: [
                for (final u in l)
                  ListTile(
                    leading: CircleAvatar(child: Text('${u['fullName']}'.split(' ').last[0])),
                    title: Text('${u['fullName']} · ${u['username']}'),
                    subtitle: Text('${u['roleName']} · ${u['department'] ?? '—'}\nVùng dữ liệu: ${scopeNames[u['effectiveScope']] ?? u['effectiveScope']}${u['dataScope'] != null ? ' (riêng)' : ''}'),
                    isThreeLine: true,
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Badge2(_statusName[u['status']]![0], tone: _statusName[u['status']]![1]),
                      if (u['mfaEnabled'] == true) const Text('MFA', style: TextStyle(fontSize: 11, color: AppColors.success)),
                    ]),
                    onTap: () => _edit(u),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _edit(Map<String, dynamic>? u) async {
    final roles = List<Map<String, dynamic>>.from(await Api.I.get('/admin/roles'));
    final depts = List<Map<String, dynamic>>.from(await Api.I.get('/admin/departments'));
    if (!mounted) return;
    final s = context.read<Session>();
    Map<String, dynamic>? full;
    if (u != null) full = Map<String, dynamic>.from(await Api.I.get('/admin/users/${u['id']}'));
    if (!mounted) return;
    final f = Map<String, dynamic>.from(full?['scopeFilters'] ?? {});
    final r = await showForm(context, u == null ? 'Tạo tài khoản' : 'Sửa ${u['username']}', [
      if (u == null) const F('username', 'Tên đăng nhập', required: true),
      F('fullName', 'Họ tên', required: true, initial: u?['fullName']),
      F('email', 'Email', initial: u?['email']),
      F('phone', 'Điện thoại', initial: u?['phone']),
      F('roleId', 'Vai', type: 'select', required: true, initial: u == null ? null : '${u['roleId']}', options: [for (final x in roles) MapEntry('${x['id']}', '${x['name']}')]),
      F('departmentId', 'Phòng ban', type: 'select', initial: u?['departmentId'] == null ? null : '${u!['departmentId']}', options: [for (final x in depts) MapEntry('${x['id']}', '${x['name']}')]),
      F('dataScope', 'Vùng dữ liệu riêng (để trống = theo vai)', type: 'select', initial: u?['dataScope'] ?? '', options: [
        const MapEntry('', 'Theo vai'), for (final e in scopeNames.entries) MapEntry(e.key, e.value)]),
      F('REGION', 'Chỉ vùng nuôi (mã, cách nhau dấu phẩy; trống = tất cả)', initial: (f['REGION'] as List?)?.join(',')),
      F('INVESTOR', 'Chỉ chủ đầu tư (mã, cách nhau dấu phẩy)', initial: (f['INVESTOR'] as List?)?.join(',')),
      if (u != null) F('status', 'Trạng thái', type: 'select', initial: u['status'], options: [for (final e in _statusName.entries) MapEntry(e.key, e.value[0])]),
      if (u == null) const F('password', 'Mật khẩu (để trống: tạo mật khẩu tạm)'),
    ], intro: 'Mã vùng: ${s.cat('REGION').map((x) => x['code']).join(', ')}', ok: 'Lưu');
    if (r == null || !mounted) return;
    List<String> split(dynamic v) => '${v ?? ''}'.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    final body = {
      ...r..removeWhere((k, v) => k == 'REGION' || k == 'INVESTOR'),
      'roleId': int.tryParse('${r['roleId']}'),
      'departmentId': r['departmentId'] == null ? null : int.tryParse('${r['departmentId']}'),
      'dataScope': (r['dataScope'] ?? '') == '' ? null : r['dataScope'],
      'scopeFilters': {'REGION': split(r['REGION']), 'INVESTOR': split(r['INVESTOR']), 'METHOD': (f['METHOD'] as List?) ?? []},
    };
    final res = await run(context, () => u == null ? Api.I.post('/admin/users', body) : Api.I.put('/admin/users/${u['id']}', body), ok: 'Đã lưu tài khoản');
    if (res != null && mounted) {
      if (res['temporaryPassword'] != null) {
        await showDialog(context: context, builder: (c) => AlertDialog(
              title: const Text('Mật khẩu tạm'),
              content: SelectableText('Gửi cho người dùng mật khẩu tạm: ${res['temporaryPassword']}\nHọ phải đổi mật khẩu ở lần đăng nhập đầu.'),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Đóng'))],
            ));
      }
      setState(() => _k = UniqueKey());
    }
    if (u != null && mounted && await confirm(context, 'Đặt lại mật khẩu?', 'Tạo mật khẩu tạm mới cho ${u['username']}? (bấm Hủy nếu không cần)', ok: 'Đặt lại')) {
      if (!mounted) return;
      final p = await run(context, () => Api.I.post('/admin/users/${u['id']}/reset-password'));
      if (p != null && mounted) toast(context, 'Mật khẩu tạm: ${p['temporaryPassword']}');
    }
  }
}

// ============================================================ Vai + vung du lieu
class _Roles extends StatefulWidget {
  const _Roles();
  @override
  State<_Roles> createState() => _RolesState();
}

class _RolesState extends State<_Roles> {
  Key _k = UniqueKey();

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(null), icon: const Icon(Icons.add), label: const Text('Thêm vai')),
      body: AsyncView<dynamic>(
        key: _k,
        load: () => Api.I.get('/admin/roles'),
        builder: (c, d, _) {
          final l = List<Map<String, dynamic>>.from(d);
          return ListView(padding: const EdgeInsets.only(bottom: 80), children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Vùng dữ liệu: Tất cả / Theo phòng ban / Chỉ gói mình phụ trách hoặc tham gia; có thể lọc thêm theo vùng nuôi, chủ đầu tư, hình thức. '
                  'Người dùng có thể có vùng riêng ghi đè vai.', style: TextStyle(color: AppColors.text2)),
            ),
            for (final r in l)
              ListTile(
                title: Text('${r['name']} (${r['code']})${r['system'] == true ? '' : ' · tự tạo'}'),
                subtitle: Text('${r['userCount']} người · ${scopeNames[r['dataScope']]}'
                    '${_filterText(s, r['scopeFilters'])}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _edit(r),
              ),
          ]);
        },
      ),
    );
  }

  String _filterText(Session s, dynamic f) {
    final m = Map<String, dynamic>.from(f ?? {});
    final parts = <String>[
      if ((m['REGION'] as List?)?.isNotEmpty == true) 'vùng ${(m['REGION'] as List).join(', ')}',
      if ((m['INVESTOR'] as List?)?.isNotEmpty == true) 'CĐT ${(m['INVESTOR'] as List).join(', ')}',
      if ((m['METHOD'] as List?)?.isNotEmpty == true) 'HT ${(m['METHOD'] as List).join(', ')}',
    ];
    return parts.isEmpty ? '' : ' · lọc ${parts.join('; ')}';
  }

  Future<void> _edit(Map<String, dynamic>? r) async {
    final roles = List<Map<String, dynamic>>.from(await Api.I.get('/admin/roles'));
    if (!mounted) return;
    final f = Map<String, dynamic>.from(r?['scopeFilters'] ?? {});
    final v = await showForm(context, r == null ? 'Thêm vai' : 'Sửa vai ${r['name']}', [
      if (r == null) const F('code', 'Mã vai (chữ thường)', required: true),
      F('name', 'Tên vai', required: true, initial: r?['name']),
      F('description', 'Mô tả', initial: r?['description']),
      F('dataScope', 'Vùng dữ liệu', type: 'select', required: true, initial: r?['dataScope'] ?? 'OWN', options: [for (final e in scopeNames.entries) MapEntry(e.key, e.value)]),
      F('REGION', 'Lọc vùng nuôi (mã, dấu phẩy)', initial: (f['REGION'] as List?)?.join(',')),
      F('INVESTOR', 'Lọc chủ đầu tư (mã, dấu phẩy)', initial: (f['INVESTOR'] as List?)?.join(',')),
      F('METHOD', 'Lọc hình thức (mã, dấu phẩy)', initial: (f['METHOD'] as List?)?.join(',')),
      if (r == null) F('copyFromRoleId', 'Sao chép quyền từ vai', type: 'select', options: [for (final x in roles) MapEntry('${x['id']}', '${x['name']}')]),
    ], ok: 'Lưu');
    if (v == null || !mounted) return;
    List<String> split(dynamic x) => '${x ?? ''}'.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final body = {
      'code': v['code'], 'name': v['name'], 'description': v['description'], 'dataScope': v['dataScope'],
      'copyFromRoleId': v['copyFromRoleId'] == null ? null : int.tryParse('${v['copyFromRoleId']}'),
      'scopeFilters': {'REGION': split(v['REGION']), 'INVESTOR': split(v['INVESTOR']), 'METHOD': split(v['METHOD'])},
    };
    final res = await run(context, () => r == null ? Api.I.post('/admin/roles', body) : Api.I.put('/admin/roles/${r['id']}', body), ok: 'Đã lưu vai');
    if (res != null) setState(() => _k = UniqueKey());
  }
}

// ============================================================ Ma tran quyen chuc nang
class _Matrix extends StatefulWidget {
  const _Matrix();
  @override
  State<_Matrix> createState() => _MatrixState();
}

class _MatrixState extends State<_Matrix> {
  String? _role;
  Key _k = UniqueKey();

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      key: _k,
      load: () => Api.I.get('/admin/permissions'),
      builder: (c, d, _) {
        final roles = List<Map<String, dynamic>>.from(d['roles']);
        final rows = List<Map<String, dynamic>>.from(d['rows']);
        _role ??= roles.first['code'];
        return ListView(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Vai'),
              items: [for (final r in roles) DropdownMenuItem(value: '${r['code']}', child: Text('${r['name']}'))],
              onChanged: (v) => setState(() => _role = v),
            ),
          ),
          for (final g in const [['AREA', 'Khu của hồ sơ gói thầu'], ['PAGE', 'Trang trong ứng dụng']]) ...[
            Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: Text(g[1], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy))),
            for (final r in rows.where((x) => x['group'] == g[0])) _row(r),
          ],
        ]);
      },
    );
  }

  Widget _row(Map<String, dynamic> r) {
    final cell = Map<String, dynamic>.from(r['cells'][_role]);
    final locked = cell['locked'] == true;
    return ListTile(
      title: Text('${r['label']}${r['sensitive'] == true ? ' 🔒' : ''}'),
      subtitle: Text([if (r['hint'] != null && '${r['hint']}'.isNotEmpty) '${r['hint']}', if (locked) 'Ô bị khóa (bảo mật)', if (cell['ownOnly'] == true) 'Chỉ gói mình phụ trách / tham gia'].join(' · ')),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [ButtonSegment(value: 'NONE', label: Text('Không')), ButtonSegment(value: 'VIEW', label: Text('Xem')), ButtonSegment(value: 'EDIT', label: Text('Sửa'))],
          selected: {'${cell['level']}'},
          onSelectionChanged: locked ? null : (v) => _save(r, v.first, cell['ownOnly'] == true),
        ),
        if (r['group'] == 'AREA')
          IconButton(
            tooltip: 'Chỉ gói mình',
            icon: Icon(cell['ownOnly'] == true ? Icons.person : Icons.person_outline, color: cell['ownOnly'] == true ? AppColors.primary : null),
            onPressed: locked ? null : () => _save(r, '${cell['level']}', cell['ownOnly'] != true),
          ),
      ]),
    );
  }

  Future<void> _save(Map<String, dynamic> r, String level, bool ownOnly) async {
    final res = await run(context, () => Api.I.put('/admin/permissions', {
          'changes': [{'resource': r['code'], 'role': _role, 'level': level, 'ownOnly': ownOnly}]
        }), ok: 'Đã đổi quyền (ghi nhật ký)');
    if (res != null) setState(() => _k = UniqueKey());
  }
}

// ============================================================ Quyen bao cao
class _ReportMatrix extends StatefulWidget {
  const _ReportMatrix();
  @override
  State<_ReportMatrix> createState() => _ReportMatrixState();
}

class _ReportMatrixState extends State<_ReportMatrix> {
  Key _k = UniqueKey();

  @override
  Widget build(BuildContext context) {
    return AsyncView<dynamic>(
      key: _k,
      load: () => Api.I.get('/admin/report-permissions'),
      builder: (c, d, _) {
        final roles = List<Map<String, dynamic>>.from(d['roles']);
        final rows = List<Map<String, dynamic>>.from(d['rows']);
        return ListView(children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Mỗi ô: Không / Xem / Xuất (Excel, PDF, CSV). Cột giá và hiệu quả trong báo cáo vẫn tự ẩn theo quyền khu Giá của vai.',
                style: TextStyle(color: AppColors.text2)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 10,
              columns: [const DataColumn(label: Text('Báo cáo')), for (final r in roles) DataColumn(label: Text('${r['code']}'.toUpperCase()))],
              rows: [
                for (final row in rows)
                  DataRow(cells: [
                    DataCell(SizedBox(width: 170, child: Text('${row['name']}'))),
                    for (final r in roles)
                      DataCell(
                        _levelChip('${row['cells'][r['code']]}'),
                        onTap: () async {
                          const order = ['NONE', 'VIEW', 'EXPORT'];
                          final next = order[(order.indexOf('${row['cells'][r['code']]}') + 1) % 3];
                          final res = await run(context, () => Api.I.put('/admin/report-permissions', {
                                'changes': [{'report': row['code'], 'role': r['code'], 'level': next}]
                              }));
                          if (res != null) setState(() => _k = UniqueKey());
                        },
                      ),
                  ]),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.all(12), child: Text('Chạm vào ô để đổi: Không → Xem → Xuất.', style: TextStyle(fontSize: 12, color: AppColors.text2))),
        ]);
      },
    );
  }

  Widget _levelChip(String l) => Badge2(levelNames[l] ?? l, tone: l == 'EXPORT' ? 'success' : l == 'VIEW' ? 'info' : '');
}

// ============================================================ Nhat ky
class _Audit extends StatefulWidget {
  const _Audit();
  @override
  State<_Audit> createState() => _AuditState();
}

class _AuditState extends State<_Audit> {
  String _kind = '';
  Key _k = UniqueKey();
  static const kinds = {'': 'Tất cả', 'SYS': 'Hệ thống', 'PERM': 'Phân quyền', 'PRICE': 'Hồ sơ giá', 'REPORT': 'Báo cáo', 'DATA': 'Dữ liệu'};

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          for (final e in kinds.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(label: Text(e.value), selected: _kind == e.key, onSelected: (_) => setState(() { _kind = e.key; _k = UniqueKey(); })),
            ),
        ]),
      ),
      Expanded(
        child: AsyncView<dynamic>(
          key: _k,
          load: () => Api.I.get('/admin/audit', {'kind': _kind, 'size': 100}),
          builder: (c, d, _) => ListView(children: [
            for (final a in List<Map<String, dynamic>>.from(d['items']))
              ListTile(
                dense: true,
                leading: Icon(a['level'] == 'WARN' ? Icons.warning_amber : a['level'] == 'ERR' ? Icons.error_outline : Icons.info_outline,
                    color: a['level'] == 'INFO' ? AppColors.info : AppColors.danger),
                title: Text('${a['action']} · ${a['target'] ?? ''}'),
                subtitle: Text('${a['username'] ?? 'Hệ thống'} · ${fmtDateTime(a['at'])} · ${a['ip'] ?? ''}'
                    '${a['detail'] != null ? '\n${a['detail']}' : ''}${a['beforeVal'] != null || a['afterVal'] != null ? '\n${a['beforeVal'] ?? ''} → ${a['afterVal'] ?? ''}' : ''}'),
              ),
          ]),
        ),
      ),
    ]);
  }
}
