import 'package:flutter/material.dart';

import 'config/settings.dart';
import 'i18n/strings.dart';
import 'pages/ai_report_page.dart';
import 'pages/add_expense_page.dart';
import 'pages/home_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/stats_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  S.current.value = AppLang.fromCode(settings.language);
  runApp(QianbaoziApp(settings: settings));
}

class QianbaoziApp extends StatefulWidget {
  final AppSettings settings;
  const QianbaoziApp({super.key, required this.settings});

  @override
  State<QianbaoziApp> createState() => _QianbaoziAppState();
}

class _QianbaoziAppState extends State<QianbaoziApp> {
  late bool _darkMode;

  @override
  void initState() {
    super.initState();
    _darkMode = widget.settings.darkMode;
  }

  void _onThemeChanged(bool dark) {
    setState(() => _darkMode = dark);
    widget.settings.setDarkMode(dark);
  }

  @override
  Widget build(BuildContext context) {
    // 监听语言变化：切换后整棵界面树重建，文案立即生效。
    return ValueListenableBuilder<AppLang>(
      valueListenable: S.current,
      builder: (context, lang, _) => MaterialApp(
      title: S.t('app_title'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      home: widget.settings.onboarded
          ? MainShell(
              settings: widget.settings,
              onThemeChanged: _onThemeChanged,
            )
          : OnboardingPage(
              settings: widget.settings,
              onFinished: () {
                setState(() {});
              },
            ),
      ),
    );
  }
}

/// 底部导航：首页 / 记账 / 统计 / AI（设计稿的 4 个 tab）。
class MainShell extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<bool> onThemeChanged;
  const MainShell({
    super.key,
    required this.settings,
    required this.onThemeChanged,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _refresh = 0;

  void _goHome() {
    setState(() {
      _index = 0;
      _refresh++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        settings: widget.settings,
        refreshKey: _refresh,
        onThemeChanged: widget.onThemeChanged,
      ),
      AddExpensePage(settings: widget.settings, onSaved: _goHome),
      StatsPage(settings: widget.settings),
      AiReportPage(settings: widget.settings),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppTheme.teal,
        onTap: (i) => setState(() {
          _index = i;
          if (i == 0) _refresh++;
        }),
        items: [
          BottomNavigationBarItem(
              icon: const Icon(Icons.home), label: S.t('tab_home')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.edit), label: S.t('tab_record')),
          BottomNavigationBarItem(
            icon: const Icon(Icons.bar_chart),
            label: S.t('tab_stats'),
          ),
          BottomNavigationBarItem(
              icon: const Icon(Icons.auto_awesome), label: S.t('tab_ai')),
        ],
      ),
    );
  }
}
