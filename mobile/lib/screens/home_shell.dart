import '../core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/app_mode.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../core/ui_prefs.dart';
import '../widgets/common.dart';
import '../widgets/lang_switch.dart';
import 'account_screen.dart';
import 'admin/admin_screen.dart';
import 'appearance_sheet.dart';
import 'approvals_screen.dart';
import 'bid_detail_screen.dart';
import 'bids_screen.dart';
import 'dashboard_screen.dart';
import 'library_screen.dart';
import 'pr_screen.dart';
import 'reports_screen.dart';
import 'tasks_screen.dart';
import 'manual_screen.dart';
import 'scenarios_screen.dart';
import '../core/nav.dart';

/// Vo ung dung: menu theo vai (prototype: menu cap 1 toi da 7 muc, moi vai chi thay phan minh dung)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _Dest {
  final String key, label;
  final IconData icon;
  final Widget Function() page;
  const _Dest(this.key, this.label, this.icon, this.page);
}

/// Logo tren nen trang (dat tren thanh tieu de / menu toi mau)
class _LogoChip extends StatelessWidget {
  final double height;
  final bool iconOnly;
  const _LogoChip({this.height = 30, this.iconOnly = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: iconOnly ? 4 : 8, vertical: 3),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
        child: AppLogo(height: height, iconOnly: iconOnly),
      );
}

/// Mau cua menu theo nen toi / sang
class _MenuColors {
  final Color bg, fg, selBg, selFg, divider;
  const _MenuColors(this.bg, this.fg, this.selBg, this.selFg, this.divider);
  factory _MenuColors.of(bool dark) => dark
      ? _MenuColors(AppColors.navy, Colors.white70, AppColors.primary, Colors.white, Colors.white24)
      : _MenuColors(Colors.white, AppColors.text2, AppColors.primary.withValues(alpha: 0.12), AppColors.primary, AppColors.border);
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  String? _wantKey;

  void _onNav() {
    final k = shellNav.value;
    if (k != null && mounted) setState(() => _wantKey = k);
  }

  @override
  void dispose() {
    shellNav.removeListener(_onNav);
    super.dispose();
  }
  int _unread = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _loadUnread();
    shellNav.addListener(_onNav);
    handleDeepLink(context);
  }

  Future<void> _loadUnread() async {
    try {
      final r = await Api.I.get('/notifications');
      if (mounted) setState(() => _unread = (r['unread'] as num).toInt());
    } catch (_) {}
  }

  List<_Dest> _dests(Session s) {
    final all = <String, _Dest>{
      'dashboard': _Dest('dashboard', 'Tổng quan'.tr, Icons.space_dashboard_outlined, () => const DashboardScreen()),
      'tasks': _Dest('tasks', 'Việc của tôi'.tr, Icons.inbox_outlined, () => const TasksScreen()),
      'bids': _Dest('bids', 'Gói thầu'.tr, Icons.folder_copy_outlined, () => const BidsScreen()),
      'approvals': _Dest('approvals', 'Phê duyệt'.tr, Icons.task_alt, () => const ApprovalsScreen()),
      'pr': _Dest('pr', 'Mua hàng PR'.tr, Icons.inventory_2_outlined, () => const PrScreen()),
      'library': _Dest('library', 'Thư viện'.tr, Icons.menu_book_outlined, () => const LibraryScreen()),
      'reports': _Dest('reports', 'Báo cáo'.tr, Icons.bar_chart, () => const ReportsScreen()),
      'admin': _Dest('admin', 'Quản trị'.tr, Icons.admin_panel_settings_outlined, () => const AdminScreen()),
    };
    return [
      ...s.menu.where(all.containsKey).map((k) => all[k]!),
      // So tay va kich ban: moi vai deu xem duoc (ban web)
      if (!kApprovalOnly) _Dest('scenarios', 'Kịch bản nghiệp vụ'.tr, Icons.route_outlined, () => const ScenariosScreen()),
      if (!kApprovalOnly) _Dest('manual', 'Sổ tay hướng dẫn'.tr, Icons.menu_book, () => const ManualScreen()),
    ];
  }

  @override
  Widget build(BuildContext context) => kApprovalOnly ? _approvalShell(context) : _webShell(context);

  /// App dien thoai: chi co man Phe duyet (kem thong bao, tai khoan)
  Widget _approvalShell(BuildContext context) {
    final s = context.watch<Session>();
    final canApprove = s.menu.contains('approvals');
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(children: [_LogoChip(height: 26, iconOnly: true), SizedBox(width: 10), Text('Phê duyệt'.tr)]),
        actions: [const LangSwitch(color: Colors.white), _notifButton(context), _userMenu(context)],
      ),
      body: canApprove
          ? const ApprovalsScreen()
          : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              EmptyView('Tài khoản của bạn không có quyền phê duyệt.\nVui lòng dùng bản web để làm các việc khác.'.tr, icon: Icons.block),
              TextButton.icon(
                onPressed: () => context.read<Session>().logout(),
                icon: const Icon(Icons.logout),
                label: Text('Đăng xuất'.tr),
              ),
            ]),
    );
  }

  Widget _notifButton(BuildContext context) => IconButton(
        tooltip: 'Thông báo'.tr,
        icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications_none)),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
          _loadUnread();
        },
      );

  /// Nut tai khoan tren thanh tieu de: tai khoan, giao dien, dang xuat
  Widget _userMenu(BuildContext context) {
    final s = context.read<Session>();
    return PopupMenuButton<String>(
      tooltip: 'Tài khoản'.tr,
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (v) {
        switch (v) {
          case 'account':
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen()));
          case 'ui':
            showAppearance(context);
          case 'logout':
            s.logout();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(enabled: false, child: Text('${s.fullName}\n${s.roleName}', style: const TextStyle(color: AppColors.text2, fontSize: 13))),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'account', child: ListTile(leading: Icon(Icons.person_outline), title: Text('Tài khoản và bảo mật'.tr), dense: true)),
        PopupMenuItem(value: 'ui', child: ListTile(leading: Icon(Icons.palette_outlined), title: Text('Giao diện'.tr), dense: true)),
        PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Đăng xuất'.tr), dense: true)),
      ],
    );
  }

  /// Ban web: day du chuc nang; menu dat trai / phai / tren / duoi, mo rong / thu gon duoc
  Widget _webShell(BuildContext context) {
    final s = context.watch<Session>();
    final ui = context.watch<UiPrefs>();
    final dests = _dests(s);
    final pages = dests.map((d) => d.page()).toList();
    if (_wantKey != null) {
      final k = dests.indexWhere((d) => d.key == _wantKey);
      if (k >= 0) _i = k;
      _wantKey = null;
    }
    final idx = pages.isEmpty ? 0 : _i.clamp(0, pages.length - 1);
    final title = dests.isEmpty ? 'Siam Brothers' : dests[idx].label;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pos = ui.menuPos;
    final side = pos == MenuPos.left || pos == MenuPos.right;
    // Man hinh hep + menu doc: dung menu truot (Drawer)
    final drawerMode = side && !wide;
    final collapsed = ui.menuCollapsed && !drawerMode;

    void select(int i) {
      setState(() => _i = i);
      if (drawerMode) _scaffoldKey.currentState?.closeDrawer();
      if (drawerMode) _scaffoldKey.currentState?.closeEndDrawer();
    }

    void toggle() => ui.update(menuCollapsed: !ui.menuCollapsed);

    final body = pages.isEmpty
        ? EmptyView('Tài khoản chưa được cấp quyền chức năng nào'.tr)
        : IndexedStack(index: idx, children: pages);

    _SideMenu sideMenu({required bool inDrawer}) => _SideMenu(
          dests: dests,
          selected: idx,
          onSelect: select,
          collapsed: inDrawer ? false : collapsed,
          dark: ui.darkMenu,
          onToggle: inDrawer ? null : toggle,
          right: pos == MenuPos.right,
        );

    final leading = drawerMode
        ? IconButton(
            tooltip: 'Menu',
            icon: const Icon(Icons.menu),
            onPressed: () => pos == MenuPos.right ? _scaffoldKey.currentState?.openEndDrawer() : _scaffoldKey.currentState?.openDrawer(),
          )
        : IconButton(
            tooltip: collapsed ? 'Mở rộng menu'.tr : 'Thu gọn menu'.tr,
            icon: Icon(collapsed ? Icons.menu : Icons.menu_open),
            onPressed: toggle,
          );

    final bar = _BarMenu(dests: dests, selected: idx, onSelect: select, collapsed: collapsed, dark: ui.darkMenu, bottom: pos == MenuPos.bottom);

    Widget content;
    if (side && wide) {
      final menu = sideMenu(inDrawer: false);
      content = Row(children: pos == MenuPos.left ? [menu, Expanded(child: body)] : [Expanded(child: body), menu]);
    } else if (pos == MenuPos.top) {
      content = Column(children: [bar, Expanded(child: body)]);
    } else {
      content = body;
    }

    final drawerMenu = Drawer(width: 280, backgroundColor: _MenuColors.of(ui.darkMenu).bg, child: sideMenu(inDrawer: true));
    return Scaffold(
      key: _scaffoldKey,
      drawer: drawerMode && pos == MenuPos.left ? drawerMenu : null,
      endDrawer: drawerMode && pos == MenuPos.right ? drawerMenu : null,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        // Menu doc ben phai: nut thu gon dat ben phai cho gan menu
        leading: pos == MenuPos.right ? null : leading,
        titleSpacing: pos == MenuPos.right ? 16 : 0,
        title: Row(children: [
          // Menu doc tren man rong da co logo; cac kieu con lai hien logo tren thanh tieu de
          if (!(side && wide)) ...[const _LogoChip(), const SizedBox(width: 14)],
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Tìm gói thầu'.tr,
            icon: const Icon(Icons.search),
            onPressed: s.canView('p-bids') ? () => showSearch(context: context, delegate: _BidSearch()) : null,
          ),
          const LangSwitch(color: Colors.white),
          _notifButton(context),
          if (!side) _userMenu(context),
          if (pos == MenuPos.right) leading,
          const SizedBox(width: 4),
        ],
      ),
      body: content,
      bottomNavigationBar: pos == MenuPos.bottom ? bar : null,
    );
  }
}

/// Menu doc (trai / phai): logo, chuc nang theo vai, tai khoan; thu gon con cot bieu tuong
class _SideMenu extends StatelessWidget {
  final List<_Dest> dests;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool collapsed, dark, right;
  final VoidCallback? onToggle;
  const _SideMenu({
    required this.dests,
    required this.selected,
    required this.onSelect,
    required this.collapsed,
    required this.dark,
    required this.right,
    this.onToggle,
  });

  Widget _item(_MenuColors c, IconData icon, String label, {bool sel = false, required VoidCallback onTap, Widget? leading}) {
    final fg = sel ? c.selFg : c.fg;
    final iconW = leading ?? Icon(icon, size: 20, color: fg);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Tooltip(
        message: collapsed ? label : '',
        waitDuration: const Duration(milliseconds: 300),
        child: Material(
          color: sel ? c.selBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: SizedBox(
              height: 42,
              child: collapsed
                  ? Center(child: iconW)
                  : Row(children: [
                      const SizedBox(width: 12),
                      iconW,
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: fg, fontSize: 14, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final c = _MenuColors.of(dark);
    final initial = s.fullName.isEmpty ? '?' : s.fullName.split(' ').last[0];
    final avatar = CircleAvatar(radius: 13, backgroundColor: AppColors.accent, child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 12)));
    final w = collapsed ? 72.0 : 248.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: w,
      decoration: BoxDecoration(
        color: c.bg,
        border: dark ? null : Border(left: right ? BorderSide(color: c.divider) : BorderSide.none, right: right ? BorderSide.none : BorderSide(color: c.divider)),
      ),
      child: SafeArea(
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: w,
            maxWidth: w,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12, 14, 12, 12),
                child: Center(child: collapsed ? const _LogoChip(height: 34, iconOnly: true) : const _LogoChip(height: 44)),
              ),
              if (!collapsed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('Quản lý đấu thầu'.tr, textAlign: TextAlign.center, style: TextStyle(color: c.fg, fontSize: 12, letterSpacing: 0.5)),
                ),
              Divider(color: c.divider, height: 1),
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
                  for (var i = 0; i < dests.length; i++) _item(c, dests[i].icon, dests[i].label, sel: i == selected, onTap: () => onSelect(i)),
                ]),
              ),
              Divider(color: c.divider, height: 1),
              const SizedBox(height: 4),
              _item(c, Icons.person, collapsed ? s.fullName : '${s.fullName} · ${s.roleName}',
                  leading: avatar, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen()))),
              _item(c, Icons.palette_outlined, 'Giao diện'.tr, onTap: () => showAppearance(context)),
              _item(c, Icons.logout, 'Đăng xuất'.tr, onTap: () => context.read<Session>().logout()),
              if (onToggle != null)
                _item(c, collapsed == right ? Icons.keyboard_double_arrow_left : Icons.keyboard_double_arrow_right,
                    collapsed ? 'Mở rộng menu'.tr : 'Thu gọn menu'.tr, onTap: onToggle!),
              const SizedBox(height: 6),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Menu ngang (tren / duoi): thu gon chi con bieu tuong
class _BarMenu extends StatelessWidget {
  final List<_Dest> dests;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool collapsed, dark, bottom;
  const _BarMenu({required this.dests, required this.selected, required this.onSelect, required this.collapsed, required this.dark, required this.bottom});

  @override
  Widget build(BuildContext context) {
    final c = _MenuColors.of(dark);
    final items = [
      for (var i = 0; i < dests.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          child: Tooltip(
            message: collapsed ? dests[i].label : '',
            child: Material(
              color: i == selected ? c.selBg : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onSelect(i),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: collapsed ? 14 : 12, vertical: 6),
                  child: _content(dests[i], i == selected ? c.selFg : c.fg, i == selected),
                ),
              ),
            ),
          ),
        ),
    ];
    return Material(
      color: c.bg,
      elevation: dark ? 0 : 1,
      child: SafeArea(
        top: false,
        bottom: bottom,
        child: LayoutBuilder(
          builder: (_, cons) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: cons.maxWidth),
              child: Row(mainAxisAlignment: bottom ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
                const SizedBox(width: 8),
                ...items,
                const SizedBox(width: 8),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(_Dest d, Color fg, bool sel) {
    final icon = Icon(d.icon, size: 20, color: fg);
    if (collapsed) return icon;
    final text = Text(d.label, style: TextStyle(color: fg, fontSize: bottom ? 12 : 14, fontWeight: sel ? FontWeight.w700 : FontWeight.w500));
    // Duoi: bieu tuong tren, chu duoi; tren: bieu tuong canh chu
    return bottom
        ? Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 2), text])
        : Row(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(width: 8), text]);
  }
}

/// Tim nhanh goi thau (thay lenh nhanh Ctrl+K cua prototype)
class _BidSearch extends SearchDelegate<String> {
  _BidSearch() : super(searchFieldLabel: 'Mã hoặc tên gói'.tr);
  @override
  List<Widget> buildActions(BuildContext context) => [IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];
  @override
  Widget buildLeading(BuildContext context) => IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, ''));
  @override
  Widget buildResults(BuildContext context) => _results(context);
  @override
  Widget buildSuggestions(BuildContext context) => query.trim().length < 2 ? EmptyView('Nhập ít nhất 2 ký tự'.tr, icon: Icons.search) : _results(context);

  Widget _results(BuildContext context) => FutureBuilder(
        future: Api.I.get('/bids', {'q': query.trim()}),
        builder: (c, s) {
          if (!s.hasData) return s.hasError ? ErrorView(s.error!) : const Center(child: CircularProgressIndicator());
          final l = List<Map<String, dynamic>>.from(s.data as List);
          if (l.isEmpty) return EmptyView('Không tìm thấy gói nào'.tr);
          return ListView(children: [
            for (final b in l)
              ListTile(
                title: Text('${b['code']} · ${b['name']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: StageChip(b, compact: true),
                onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: '${b['code']}'))),
              ),
          ]);
        },
      );
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Thông báo'.tr)),
      body: AsyncView<dynamic>(
        load: () => Api.I.get('/notifications'),
        builder: (c, d, reload) {
          final items = List<Map<String, dynamic>>.from(d['items']);
          if (items.isEmpty) return ListView(children: [EmptyView('Chưa có thông báo'.tr, icon: Icons.notifications_none)]);
          return ListView(children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () async {
                await run(c, () => Api.I.post('/notifications/read-all'));
                reload();
              }, child: Text('Đánh dấu đã đọc tất cả'.tr)),
            ),
            for (final n in items)
              ListTile(
                leading: Icon(toneIcon(n['tone']), color: Tone.of(n['tone']).fg),
                title: Text('${n['title']}', style: TextStyle(fontWeight: n['read'] == true ? FontWeight.normal : FontWeight.w700)),
                subtitle: Text([if (n['body'] != null) '${n['body']}', fmtDateTime(n['createdAt'])].join('\n')),
                isThreeLine: n['body'] != null,
                onTap: () async {
                  await Api.I.post('/notifications/${n['id']}/read').catchError((_) => null);
                  final link = '${n['link'] ?? ''}';
                  final m = RegExp(r'^/bids/([^#]+)(#(.+))?').firstMatch(link);
                  if (m != null && c.mounted) {
                    await Navigator.push(c, MaterialPageRoute(builder: (_) => BidDetailScreen(code: m.group(1)!, zone: m.group(3))));
                  }
                  reload();
                },
              ),
          ]);
        },
      ),
    );
  }
}
