import '../core/i18n.dart';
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
      for (final e in [['regions', 'REGION', 'Vùng'.tr], ['investors', 'INVESTOR', 'Chủ đầu tư'.tr], ['methods', 'METHOD', 'Hình thức'.tr]])
        if ((scope[e[0]] as List?)?.isNotEmpty == true) '${e[2]}: ${(scope[e[0]] as List).map((c) => s.catName(e[1], '$c')).join(', ')}',
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Tài khoản'.tr)),
      body: ListView(children: [
        SectionCard(
          title: s.fullName,
          subtitle: '${me['username']} · ${me['email'] ?? ''}',
          child: Column(children: [
            KV('Vai', s.roleName),
            KV('Phòng ban'.tr, '${me['department'] ?? '—'}'),
            KV('Vùng dữ liệu'.tr, scopeNames[scope['type']] ?? '${scope['type']}'),
            if (filters.isNotEmpty) KV('Lọc thêm'.tr, filters.join('\n')),
            KV('Đăng nhập gần nhất'.tr, fmtDateTime(me['lastLoginAt'])),
          ]),
        ),
        SectionCard(
          title: 'Quyền của tôi'.tr,
          subtitle: 'Do Quản trị IT cấp theo vai'.tr,
          child: Column(children: [
            for (final e in Map<String, dynamic>.from(me['permissions'] ?? {}).entries)
              if (e.value != 'NONE')
                KV(e.key, '${levelNames[e.value]}${me['ownOnly']?[e.key] == true ? ' (${'chỉ gói mình'.tr})' : ''}'),
            const Divider(),
            for (final r in s.reports) KV('Báo cáo'.tr, '${r['name']} · ${levelNames[r['level']]}'),
          ]),
        ),
        SectionCard(
          title: 'Bảo mật'.tr,
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.password),
              title: Text('Đổi mật khẩu'.tr),
              onTap: () async {
                final r = await showForm(context, 'Đổi mật khẩu'.tr, [
                  F('oldPassword', 'Mật khẩu hiện tại'.tr, required: true),
                  F('newPassword', 'Mật khẩu mới (≥ 8 ký tự, có chữ và số)'.tr, required: true),
                ]);
                if (r == null || !context.mounted) return;
                await run(context, () => Api.I.post('/auth/change-password', r), ok: 'Đã đổi mật khẩu'.tr);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.verified_user_outlined),
              title: Text('Xác thực hai lớp (MFA)'.tr),
              value: me['mfaEnabled'] == true,
              onChanged: (v) async {
                if (v) {
                  final setup = await run(context, () => Api.I.post('/auth/mfa/setup'));
                  if (setup == null || !context.mounted) return;
                  final r = await showForm(context, 'Bật xác thực hai lớp'.tr, [F('code', 'Mã 6 số từ ứng dụng xác thực'.tr, required: true)],
                      intro: trf('Thêm khóa sau vào Google / Microsoft Authenticator:\n{0}', [setup['secret']]));
                  if (r == null || !context.mounted) return;
                  await run(context, () => Api.I.post('/auth/mfa/enable', r), ok: 'Đã bật MFA'.tr);
                } else {
                  await run(context, () => Api.I.post('/auth/mfa/disable'), ok: 'Đã tắt MFA'.tr);
                }
                await s.refresh();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dns_outlined),
              title: Text('Máy chủ'.tr),
              subtitle: Text(Api.I.baseUrl),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: AppColors.danger),
              title: Text('Đăng xuất'.tr),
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
