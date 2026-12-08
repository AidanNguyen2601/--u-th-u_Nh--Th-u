import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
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
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final dests = _dests(s);
    // Thanh duoi toi da 4 muc + "Them"
    final primary = dests.length <= 5 ? dests : dests.take(4).toList();
    final extra = dests.length <= 5 ? <_Dest>[] : dests.skip(4).toList();
    final pages = [...primary.map((d) => d.page()), _MoreScreen(extra: extra)];
    final idx = _i.clamp(0, pages.length - 1);
    final title = idx < primary.length ? primary[idx].label : 'Thêm';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Tìm gói thầu',
            icon: const Icon(Icons.search),
            onPressed: s.canView('p-bids') ? () => showSearch(context: context, delegate: _BidSearch()) : null,
          ),
          IconButton(
            tooltip: 'Thông báo',
            icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications_none)),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
              _loadUnread();
            },
          ),
        ],
      ),
      body: IndexedStack(index: idx, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => setState(() => _i = i),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final d in primary) NavigationDestination(icon: Icon(d.icon), label: d.label),
          const NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Thêm'),
        ],
      ),
    );
  }
}

class _MoreScreen extends StatelessWidget {
  final List<_Dest> extra;
  const _MoreScreen({required this.extra});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return ListView(children: [
      Card(
        margin: const EdgeInsets.all(12),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: AppColors.primary, child: Text(s.fullName.isEmpty ? '?' : s.fullName.split(' ').last[0], style: const TextStyle(color: Colors.white))),
          title: Text(s.fullName),
          subtitle: Text('${s.roleName} · ${s.me?['department'] ?? ''}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
        ),
      ),
      for (final d in extra)
        ListTile(
          leading: Icon(d.icon, color: AppColors.primary),
          title: Text(d.label),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(d.label)), body: d.page()))),
        ),
      ListTile(
        leading: const Icon(Icons.person_outline, color: AppColors.primary),
        title: const Text('Tài khoản và bảo mật'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
      ),
      ListTile(
        leading: const Icon(Icons.logout, color: AppColors.danger),
        title: const Text('Đăng xuất'),
        onTap: () => context.read<Session>().logout(),
      ),
    ]);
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
