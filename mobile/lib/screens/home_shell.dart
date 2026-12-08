import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/app_mode.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../widgets/common.dart';
import 'account_screen.dart';
import 'admin/admin_screen.dart';
import 'approvals_screen.dart';
import 'bid_detail_screen.dart';
import 'bids_screen.dart';
import 'library_screen.dart';
import 'pr_screen.dart';
import 'reports_screen.dart';
import 'tasks_screen.dart';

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

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    try {
      final r = await Api.I.get('/notifications');
      if (mounted) setState(() => _unread = (r['unread'] as num).toInt());
    } catch (_) {}
  }

  List<_Dest> _dests(Session s) {
    final all = <String, _Dest>{
      'tasks': _Dest('tasks', 'Việc của tôi', Icons.inbox_outlined, () => const TasksScreen()),
      'bids': _Dest('bids', 'Gói thầu', Icons.folder_copy_outlined, () => const BidsScreen()),
      'approvals': _Dest('approvals', 'Phê duyệt', Icons.task_alt, () => const ApprovalsScreen()),
      'pr': _Dest('pr', 'Mua hàng PR', Icons.inventory_2_outlined, () => const PrScreen()),
      'library': _Dest('library', 'Thư viện', Icons.menu_book_outlined, () => const LibraryScreen()),
      'reports': _Dest('reports', 'Báo cáo', Icons.bar_chart, () => const ReportsScreen()),
      'admin': _Dest('admin', 'Quản trị', Icons.admin_panel_settings_outlined, () => const AdminScreen()),
    };
    return s.menu.where(all.containsKey).map((k) => all[k]!).toList();
  }

  @override
  Widget build(BuildContext context) => kApprovalOnly ? _approvalShell(context) : _webShell(context);

  /// App dien thoai: chi co man Phe duyet (kem thong bao, tai khoan)
  Widget _approvalShell(BuildContext context) {
    final s = context.watch<Session>();
    final canApprove = s.menu.contains('approvals');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phê duyệt'),
        actions: [
          _notifButton(context),
          IconButton(
            tooltip: 'Tài khoản',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
          ),
        ],
      ),
      body: canApprove
          ? const ApprovalsScreen()
          : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const EmptyView('Tài khoản của bạn không có quyền phê duyệt.\nVui lòng dùng bản web để làm các việc khác.', icon: Icons.block),
              TextButton.icon(
                onPressed: () => context.read<Session>().logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất'),
              ),
            ]),
    );
  }

  Widget _notifButton(BuildContext context) => IconButton(
        tooltip: 'Thông báo',
        icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications_none)),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
          _loadUnread();
        },
      );

  /// Ban web: day du chuc nang, menu ben trai
  Widget _webShell(BuildContext context) {
    final s = context.watch<Session>();
    final dests = _dests(s);
    final pages = dests.map((d) => d.page()).toList();
    final idx = pages.isEmpty ? 0 : _i.clamp(0, pages.length - 1);
    final title = dests.isEmpty ? 'Siam Brothers' : dests[idx].label;
    // Man hinh rong (web/tablet): sidebar co dinh ben trai; man hinh hep: menu truot tu trai (Drawer)
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final menu = _SideMenu(
      dests: dests,
      selected: idx,
      onSelect: (i) {
        setState(() => _i = i);
        if (!wide) Navigator.of(context).maybePop();
      },
    );
    final body = pages.isEmpty
        ? const EmptyView('Tài khoản chưa được cấp quyền chức năng nào')
        : IndexedStack(index: idx, children: pages);
    return Scaffold(
      drawer: wide ? null : Drawer(width: 280, backgroundColor: AppColors.navy, child: menu),
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Tìm gói thầu',
            icon: const Icon(Icons.search),
            onPressed: s.canView('p-bids') ? () => showSearch(context: context, delegate: _BidSearch()) : null,
          ),
          _notifButton(context),
        ],
      ),
      body: wide
          ? Row(children: [
              SizedBox(width: 240, child: ColoredBox(color: AppColors.navy, child: menu)),
              Expanded(child: body),
            ])
          : body,
    );
  }
}

/// Menu doc ben trai: logo, cac chuc nang theo vai, tai khoan va dang xuat o cuoi
class _SideMenu extends StatelessWidget {
  final List<_Dest> dests;
  final int selected;
  final ValueChanged<int> onSelect;
  const _SideMenu({required this.dests, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    const fg = Colors.white70;
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Text('Siam Brothers\nQuản lý đấu thầu',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16, height: 1.3)),
        ),
        const Divider(color: Colors.white24, height: 1),
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
            for (var i = 0; i < dests.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: ListTile(
                  dense: true,
                  selected: i == selected,
                  selectedTileColor: AppColors.primary,
                  selectedColor: Colors.white,
                  iconColor: fg,
                  textColor: fg,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  leading: Icon(dests[i].icon, size: 20),
                  title: Text(dests[i].label, style: const TextStyle(fontSize: 14)),
                  onTap: () => onSelect(i),
                ),
              ),
          ]),
        ),
        const Divider(color: Colors.white24, height: 1),
        ListTile(
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primary,
            child: Text(s.fullName.isEmpty ? '?' : s.fullName.split(' ').last[0], style: const TextStyle(color: Colors.white)),
          ),
          title: Text(s.fullName, style: const TextStyle(color: Colors.white, fontSize: 14), overflow: TextOverflow.ellipsis),
          subtitle: Text('${s.roleName} · ${s.me?['department'] ?? ''}',
              style: const TextStyle(color: Colors.white60, fontSize: 12), overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.manage_accounts_outlined, color: fg, size: 20),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
        ),
        ListTile(
          dense: true,
          leading: const Icon(Icons.logout, color: fg, size: 20),
          title: const Text('Đăng xuất', style: TextStyle(color: fg)),
          onTap: () => context.read<Session>().logout(),
        ),
        const SizedBox(height: 8),
      ]),
    );
  }
}

/// Tim nhanh goi thau (thay lenh nhanh Ctrl+K cua prototype)
class _BidSearch extends SearchDelegate<String> {
  _BidSearch() : super(searchFieldLabel: 'Mã hoặc tên gói');
  @override
  List<Widget> buildActions(BuildContext context) => [IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];
  @override
  Widget buildLeading(BuildContext context) => IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, ''));
  @override
  Widget buildResults(BuildContext context) => _results(context);
  @override
  Widget buildSuggestions(BuildContext context) => query.trim().length < 2 ? const EmptyView('Nhập ít nhất 2 ký tự', icon: Icons.search) : _results(context);

  Widget _results(BuildContext context) => FutureBuilder(
        future: Api.I.get('/bids', {'q': query.trim()}),
        builder: (c, s) {
          if (!s.hasData) return s.hasError ? ErrorView(s.error!) : const Center(child: CircularProgressIndicator());
          final l = List<Map<String, dynamic>>.from(s.data as List);
          if (l.isEmpty) return const EmptyView('Không tìm thấy gói nào');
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
      appBar: AppBar(title: const Text('Thông báo')),
      body: AsyncView<dynamic>(
        load: () => Api.I.get('/notifications'),
        builder: (c, d, reload) {
          final items = List<Map<String, dynamic>>.from(d['items']);
          if (items.isEmpty) return ListView(children: const [EmptyView('Chưa có thông báo', icon: Icons.notifications_none)]);
          return ListView(children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () async {
                await run(c, () => Api.I.post('/notifications/read-all'));
                reload();
              }, child: const Text('Đánh dấu đã đọc tất cả')),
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
