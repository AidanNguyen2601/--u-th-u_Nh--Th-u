import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/session.dart';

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
        title: const Text('Địa chỉ máy chủ'),
        content: TextField(controller: ctl, decoration: const InputDecoration(labelText: 'Ví dụ: http://192.168.1.10:8080')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Lưu')),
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
                    const Icon(Icons.waves, color: AppColors.primary, size: 40),
                    const SizedBox(height: 8),
                    const Text('Siam Brothers', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
                    const Text('Quản lý đấu thầu', textAlign: TextAlign.center, style: TextStyle(color: AppColors.text2)),
                    const SizedBox(height: 24),
                    if (_mfaToken == null) ...[
                      TextField(controller: _user, decoration: const InputDecoration(labelText: 'Tên đăng nhập', prefixIcon: Icon(Icons.person_outline)), textInputAction: TextInputAction.next),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pass,
                        obscureText: _hide,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Mật khẩu',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)),
                        ),
                      ),
                    ] else ...[
                      const Text('Xác thực hai lớp', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      const Text('Nhập mã 6 số trong ứng dụng xác thực của bạn.', style: TextStyle(color: AppColors.text2)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _otp,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(labelText: 'Mã xác thực', prefixIcon: Icon(Icons.verified_user_outlined)),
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
                          : Text(_mfaToken == null ? 'Đăng nhập' : 'Xác nhận'),
                    ),
                    if (_mfaToken != null)
                      TextButton(onPressed: () => setState(() => _mfaToken = null), child: const Text('Quay lại')),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _server,
                      icon: const Icon(Icons.dns_outlined, size: 16),
                      label: Text('Máy chủ: ${Api.I.baseUrl}', style: const TextStyle(fontSize: 12)),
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
