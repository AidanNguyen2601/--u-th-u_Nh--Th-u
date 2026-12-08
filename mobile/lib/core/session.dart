import 'package:flutter/foundation.dart';

import 'api.dart';

/// Phien dang nhap + quyen da tinh san tu /auth/me
class Session extends ChangeNotifier {
  Map<String, dynamic>? me;
  Map<String, dynamic> catalog = {};
  bool loading = true;

  bool get loggedIn => me != null;
  String get roleCode => (me?['role']?['code'] ?? '') as String;
  String get roleName => (me?['role']?['name'] ?? '') as String;
  String get fullName => (me?['fullName'] ?? '') as String;
  List<String> get menu => List<String>.from(me?['menu'] ?? const []);
  List<Map<String, dynamic>> get reports => List<Map<String, dynamic>>.from(me?['reports'] ?? const []);
  bool get canCreateBid => me?['canCreateBid'] == true;

  /// NONE | VIEW | EDIT theo vai (chua xet tung goi)
  String perm(String code) => (me?['permissions']?[code] ?? 'NONE') as String;
  bool canView(String code) => perm(code) != 'NONE';
  bool canEdit(String code) => perm(code) == 'EDIT';

  Future<void> init() async {
    await Api.I.load();
    Api.I.onUnauthorized = () {
      me = null;
      Api.I.setToken(null);
      notifyListeners();
    };
    if (Api.I.token != null) {
      try {
        await refresh();
      } catch (_) {
        await Api.I.setToken(null);
      }
    }
    loading = false;
    notifyListeners();
  }

  /// Tra ve mfaToken neu can buoc 2, null neu da dang nhap xong
  Future<String?> login(String username, String password) async {
    final r = await Api.I.post('/auth/login', {'username': username, 'password': password});
    if (r['mfaRequired'] == true) return r['mfaToken'] as String;
    await _done(r['token'] as String);
    return null;
  }

  Future<void> verifyMfa(String mfaToken, String code) async {
    final r = await Api.I.post('/auth/mfa/verify', {'mfaToken': mfaToken, 'code': code});
    await _done(r['token'] as String);
  }

  Future<void> _done(String token) async {
    await Api.I.setToken(token);
    await refresh();
  }

  Future<void> refresh() async {
    me = Map<String, dynamic>.from(await Api.I.get('/auth/me'));
    catalog = Map<String, dynamic>.from(await Api.I.get('/catalog'));
    notifyListeners();
  }

  Future<void> logout() async {
    await Api.I.setToken(null);
    me = null;
    notifyListeners();
  }

  List<Map<String, dynamic>> cat(String type) => List<Map<String, dynamic>>.from(catalog[type] ?? const []);

  String catName(String type, String? code) {
    if (code == null) return '—';
    for (final i in cat(type)) {
      if (i['code'] == code) return '${i['name']}';
    }
    return code;
  }
}
