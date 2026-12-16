import 'package:flutter/material.dart';

import 'background.dart';
import 'data/app_store.dart';
import 'notifications/reminder_scheduler.dart';
import 'ui/app_sync.dart';
import 'ui/family_page.dart';
import 'ui/month_page.dart';
import 'ui/today_page.dart';
import 'ui/wallpaper_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.load();
  await ReminderScheduler.instance.init();
  // Mỗi lần mở app và mỗi khi dữ liệu đổi: hẹn lại nhắc nhở, vẽ sẵn tờ lịch.
  AppSync(store).start();
  runApp(LichBlocApp(store: store));
}

/// Điểm vào khi native chạy Flutter ngầm để vẽ tờ lịch (Android WorkManager,
/// iOS App Intent). Phải nằm trong main.dart để native tìm được theo tên.
@pragma('vm:entry-point')
Future<void> backgroundMain() => runBackgroundRender();

class LichBlocApp extends StatelessWidget {
  const LichBlocApp({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: MaterialApp(
        title: 'Lịch Bloc',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC8471F)),
          scaffoldBackgroundColor: const Color(0xFFF3EEE3),
          appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent),
        ),
        home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _pages = [TodayPage(), MonthPage(), FamilyPage(), WallpaperPage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Hôm nay'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Lịch tháng'),
          NavigationDestination(icon: Icon(Icons.family_restroom), label: 'Gia đình'),
          NavigationDestination(icon: Icon(Icons.wallpaper), label: 'Hình nền'),
        ],
      ),
    );
  }
}
