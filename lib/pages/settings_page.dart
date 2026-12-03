import 'package:flutter/material.dart';

import '../config/settings.dart';
import '../services/notification_bridge.dart';
import 'about_page.dart';

/// 设置页：预算、排序、深色模式、通知自动记账、AI 设置。
/// 参考 ai_studio 的 settings_page.dart：接口地址 / API Key / 模型 ID
/// 只存在手机本地（SharedPreferences），不上传。
class SettingsPage extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<bool>? onThemeChanged;
  const SettingsPage({super.key, required this.settings, this.onThemeChanged});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _budgetCtrl;
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _modelCtrl;
  late String _sort;
  late bool _dark;
  late bool _notifyAuto;
  bool _listenerEnabled = false;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _budgetCtrl = TextEditingController(
      text: s.monthlyBudget.toStringAsFixed(0),
    );
    _baseUrlCtrl = TextEditingController(text: s.aiBaseUrl);
    _keyCtrl = TextEditingController(text: s.aiApiKey);
    _modelCtrl = TextEditingController(text: s.aiModel);
    _sort = s.defaultSort;
    _dark = s.darkMode;
    _notifyAuto = s.notificationAuto;
    _checkListener();
  }

  Future<void> _checkListener() async {
    final enabled = await NotificationBridge.isListenerEnabled();
    if (mounted) setState(() => _listenerEnabled = enabled);
  }

  @override
  void dispose() {
    _budgetCtrl.dispose();
    _baseUrlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final budget = double.tryParse(_budgetCtrl.text.trim());
    if (budget != null && budget > 0) {
      await widget.settings.setMonthlyBudget(budget);
    }
    await widget.settings.setDefaultSort(_sort);
    await widget.settings.setDarkMode(_dark);
    await widget.settings.setNotificationAuto(_notifyAuto);
    await widget.settings.setAiBaseUrl(_baseUrlCtrl.text.trim());
    await widget.settings.setAiApiKey(_keyCtrl.text.trim());
    await widget.settings.setAiModel(_modelCtrl.text.trim());
    widget.onThemeChanged?.call(_dark);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('设置已保存到本机。')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AboutPage()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('记账设置', style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: _budgetCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '每月预算（元）'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _sort,
            decoration: const InputDecoration(labelText: '默认排序'),
            items: const [
              DropdownMenuItem(value: 'date_desc', child: Text('最新在前')),
              DropdownMenuItem(value: 'date_asc', child: Text('最早在前')),
              DropdownMenuItem(value: 'amount_desc', child: Text('金额从高到低')),
              DropdownMenuItem(value: 'amount_asc', child: Text('金额从低到高')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _sort = v);
            },
          ),
          SwitchListTile(
            title: const Text('深色模式'),
            value: _dark,
            onChanged: (v) => setState(() => _dark = v),
          ),
          const Divider(),
          Text('通知自动记账（可选 / 加分项）',
              style: Theme.of(context).textTheme.titleMedium),
          const Text(
            '打开后，App 会监听微信 / 支付宝的支付通知，在本机解析出金额和商家，'
            '变成“待确认”的支出，由你确认后才入库。解析只在本机做，不上传；'
            '通知格式一变就可能解析失败或漏记，所以它只是辅助，不能替代账单导入。',
          ),
          SwitchListTile(
            title: const Text('开启通知自动记账'),
            value: _notifyAuto,
            onChanged: (v) => setState(() => _notifyAuto = v),
          ),
          ListTile(
            title: Text(
              '系统通知读取权限：${_listenerEnabled ? '已授权' : '未授权'}',
            ),
            trailing: FilledButton(
              onPressed: () async {
                await NotificationBridge.openListenerSettings();
                await Future.delayed(const Duration(seconds: 1));
                _checkListener();
              },
              child: const Text('去授权'),
            ),
          ),
          ListTile(
            title: const Text('立即同步一次通知'),
            trailing: FilledButton(
              onPressed: () async {
                final n = await NotificationBridge.syncPendingPayments();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('抓到 $n 笔待确认支出（请回首页确认）。')),
                  );
                }
              },
              child: const Text('同步'),
            ),
          ),
          const Divider(),
          Text('AI 设置（直连大模型）',
              style: Theme.of(context).textTheme.titleMedium),
          const Text(
            '手机直接调用大模型接口，不经过自己的服务器。Key 只存在本机。'
            'OpenAI 兼容接口都可用，例如 DeepSeek：接口地址填 '
            'https://api.deepseek.com/v1 ，模型填 deepseek-chat（纯文本，'
            '拍票识别需要支持图片的模型）。',
          ),
          TextField(
            controller: _baseUrlCtrl,
            decoration: const InputDecoration(labelText: '接口地址'),
          ),
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'API Key'),
          ),
          TextField(
            controller: _modelCtrl,
            decoration: const InputDecoration(labelText: '模型 ID'),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('保存设置')),
        ],
      ),
    );
  }
}
