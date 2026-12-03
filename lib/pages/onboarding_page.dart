import 'package:flutter/material.dart';

import '../config/settings.dart';

/// 首次启动引导（三步），参考 ai_studio 的 onboarding_page.dart。
/// 完成后把 onboarded 写进 SharedPreferences，下次直接进首页。
class OnboardingPage extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onFinished;
  const OnboardingPage({
    super.key,
    required this.settings,
    required this.onFinished,
  });

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  static const _steps = [
    (
      Icons.account_balance_wallet,
      '钱袋子',
      '大学生自己的 AI 记账管家：记账、统计、AI 月报，都在手机上。',
    ),
    (
      Icons.receipt_long,
      '账单不用一笔笔输',
      '微信 / 支付宝导出账单文件，一键导入；支付通知也能自动记一笔，待你确认。',
    ),
    (
      Icons.auto_awesome,
      'AI 帮你省钱',
      '拍小票识别金额，在设置页填上大模型 Key，就能让 AI 写月度消费报告。Key 只存在本机。',
    ),
  ];

  Future<void> _finish() async {
    await widget.settings.setOnboarded(true);
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _steps.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _steps[i];
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 96, color: Colors.teal),
                        const SizedBox(height: 32),
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          body,
                          style: Theme.of(context).textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _steps.length,
                (i) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page ? Colors.teal : Colors.grey,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FilledButton(
                onPressed: () {
                  if (_page == _steps.length - 1) {
                    _finish();
                  } else {
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  }
                },
                child: Text(_page == _steps.length - 1 ? '开始记账' : '下一步'),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
