import '../core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import '../widgets/lang_switch.dart';

/// P01 Dang nhap + xac thuc hai lop (MFA)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _otp = TextEditingController();
  String? _mfaToken;
  String? _error;
  bool _busy = false;
  bool _hide = true;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final s = context.read<Session>();
    try {
      if (_mfaToken == null) {
        final t = await s.login(_user.text.trim(), _pass.text);
        if (t != null) setState(() => _mfaToken = t);
      } else {
        await s.verifyMfa(_mfaToken!, _otp.text.trim());
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _server() async {
    final ctl = TextEditingController(text: Api.I.baseUrl);
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Địa chỉ máy chủ'.tr),
        content: TextField(controller: ctl, decoration: InputDecoration(labelText: 'Ví dụ: http://192.168.1.10:8080'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text('Hủy'.tr)),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: Text('Lưu'.tr)),
        ],
      ),
    );
    if (r != null && r.trim().isNotEmpty) {
      await Api.I.setBase(r);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, actions: const [LangSwitch(color: Colors.white), SizedBox(width: 8)]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Center(child: AppLogo(height: 64)),
                    const SizedBox(height: 10),
                    Text('Quản lý đấu thầu'.tr, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text2)),
                    const SizedBox(height: 24),
                    if (_mfaToken == null) ...[
                      TextField(controller: _user, decoration: InputDecoration(labelText: 'Tên đăng nhập'.tr, prefixIcon: Icon(Icons.person_outline)), textInputAction: TextInputAction.next),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pass,
                        obscureText: _hide,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Mật khẩu'.tr,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)),
                        ),
                      ),
                    ] else ...[
                      Text('Xác thực hai lớp'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('Nhập mã 6 số trong ứng dụng xác thực của bạn.'.tr, style: TextStyle(color: AppColors.text2)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _otp,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(labelText: 'Mã xác thực'.tr, prefixIcon: Icon(Icons.verified_user_outlined)),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: AppColors.danger)),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                      child: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_mfaToken == null ? 'Đăng nhập'.tr : 'Xác nhận'.tr),
                    ),
                    if (_mfaToken != null)
                      TextButton(onPressed: () => setState(() => _mfaToken = null), child: Text('Quay lại'.tr)),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _server,
                      icon: const Icon(Icons.dns_outlined, size: 16),
                      label: Text(trf('Máy chủ: {0}', [Api.I.baseUrl]), style: const TextStyle(fontSize: 12)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
