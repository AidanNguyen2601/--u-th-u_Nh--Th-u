import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// P14 Tai khoan: thong tin, quyen cua toi, doi mat khau, xac thuc hai lop
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final me = s.me ?? {};
    final scope = Map<String, dynamic>.from(me['dataScope'] ?? {});
    final filters = [
      for (final e in const [['regions', 'REGION', 'Vùng'], ['investors', 'INVESTOR', 'Chủ đầu tư'], ['methods', 'METHOD', 'Hình thức']])
        if ((scope[e[0]] as List?)?.isNotEmpty == true) '${e[2]}: ${(scope[e[0]] as List).map((c) => s.catName(e[1], '$c')).join(', ')}',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ListView(children: [
        SectionCard(
          title: s.fullName,
          subtitle: '${me['username']} · ${me['email'] ?? ''}',
          child: Column(children: [
            KV('Vai', s.roleName),
            KV('Phòng ban', '${me['department'] ?? '—'}'),
            KV('Vùng dữ liệu', scopeNames[scope['type']] ?? '${scope['type']}'),
            if (filters.isNotEmpty) KV('Lọc thêm', filters.join('\n')),
            KV('Đăng nhập gần nhất', fmtDateTime(me['lastLoginAt'])),
          ]),
        ),
        SectionCard(
          title: 'Quyền của tôi',
          subtitle: 'Do Quản trị IT cấp theo vai',
          child: Column(children: [
            for (final e in Map<String, dynamic>.from(me['permissions'] ?? {}).entries)
              if (e.value != 'NONE')
                KV(e.key, '${levelNames[e.value]}${me['ownOnly']?[e.key] == true ? ' (chỉ gói mình)' : ''}'),
            const Divider(),
            for (final r in s.reports) KV('Báo cáo', '${r['name']} · ${levelNames[r['level']]}'),
          ]),
        ),
        SectionCard(
          title: 'Bảo mật',
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.password),
              title: const Text('Đổi mật khẩu'),
              onTap: () async {
                final r = await showForm(context, 'Đổi mật khẩu', const [
                  F('oldPassword', 'Mật khẩu hiện tại', required: true),
                  F('newPassword', 'Mật khẩu mới (≥ 8 ký tự, có chữ và số)', required: true),
                ]);
                if (r == null || !context.mounted) return;
                await run(context, () => Api.I.post('/auth/change-password', r), ok: 'Đã đổi mật khẩu');
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.verified_user_outlined),
              title: const Text('Xác thực hai lớp (MFA)'),
              value: me['mfaEnabled'] == true,
              onChanged: (v) async {
                if (v) {
                  final setup = await run(context, () => Api.I.post('/auth/mfa/setup'));
                  if (setup == null || !context.mounted) return;
                  final r = await showForm(context, 'Bật xác thực hai lớp', const [F('code', 'Mã 6 số từ ứng dụng xác thực', required: true)],
                      intro: 'Thêm khóa sau vào Google / Microsoft Authenticator:\n${setup['secret']}');
                  if (r == null || !context.mounted) return;
                  await run(context, () => Api.I.post('/auth/mfa/enable', r), ok: 'Đã bật MFA');
                } else {
                  await run(context, () => Api.I.post('/auth/mfa/disable'), ok: 'Đã tắt MFA');
                }
                await s.refresh();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dns_outlined),
              title: const Text('Máy chủ'),
              subtitle: Text(Api.I.baseUrl),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: AppColors.danger),
              title: const Text('Đăng xuất'),
              onTap: () {
                Navigator.popUntil(context, (r) => r.isFirst);
                s.logout();
              },
            ),
          ]),
        ),
      ]),
    );
  }
}
