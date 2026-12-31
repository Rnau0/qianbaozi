import 'package:flutter/material.dart';

import '../config/settings.dart';
import '../i18n/strings.dart';
import '../services/update_service.dart';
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
  String _version = '';
  bool _checkingUpdate = false;
  double? _downloadProgress;
  UpdateInfo? _updateInfo;
  String? _updateMessage;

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
    UpdateService.currentVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _checkingUpdate = true;
      _updateMessage = S.t('checking');
      _updateInfo = null;
    });
    try {
      final info = await UpdateService.check();
      if (!mounted) return;
      setState(() {
        _updateInfo = info;
        _updateMessage = info == null
            ? S.t('up_to_date')
            : S.t('new_version').fill({'v': info.tag});
      });
    } catch (_) {
      if (mounted) setState(() => _updateMessage = S.t('update_failed'));
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _downloadAndInstall() async {
    final info = _updateInfo;
    if (info == null) return;
    setState(() => _downloadProgress = 0);
    try {
      final path = await UpdateService.download(
        info,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      await UpdateService.install(path);
    } catch (_) {
      if (mounted) setState(() => _updateMessage = S.t('update_failed'));
    } finally {
      if (mounted) setState(() => _downloadProgress = null);
    }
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
        SnackBar(content: Text(S.t('settings_saved'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t('settings_title')),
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
          DropdownButtonFormField<AppLang>(
            initialValue: S.current.value,
            decoration: InputDecoration(labelText: S.t('language')),
            items: AppLang.values
                .map((l) => DropdownMenuItem(
                      value: l,
                      child: Text(l.displayName),
                    ))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              S.current.value = v;
              widget.settings.setLanguage(v.code);
              setState(() {});
            },
          ),
          const SizedBox(height: 16),
          Text(S.t('record_settings'),
              style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: _budgetCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: S.t('monthly_budget')),
          ),
          DropdownButtonFormField<String>(
            initialValue: _sort,
            decoration: InputDecoration(labelText: S.t('default_sort')),
            items: [
              DropdownMenuItem(
                  value: 'date_desc', child: Text(S.t('sort_date_desc'))),
              DropdownMenuItem(
                  value: 'date_asc', child: Text(S.t('sort_date_asc'))),
              DropdownMenuItem(
                  value: 'amount_desc',
                  child: Text(S.t('sort_amount_desc'))),
              DropdownMenuItem(
                  value: 'amount_asc', child: Text(S.t('sort_amount_asc'))),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _sort = v);
            },
          ),
          SwitchListTile(
            title: Text(S.t('dark_mode')),
            value: _dark,
            onChanged: (v) => setState(() => _dark = v),
          ),
          const Divider(),
          Text(S.t('notify_section'),
              style: Theme.of(context).textTheme.titleMedium),
          const Text(
            '打开后，App 会监听微信 / 支付宝的支付通知，在本机解析出金额和商家，'
            '变成“待确认”的支出，由你确认后才入库。解析只在本机做，不上传；'
            '通知格式一变就可能解析失败或漏记，所以它只是辅助，不能替代账单导入。',
          ),
          SwitchListTile(
            title: Text(S.t('notify_enable')),
            value: _notifyAuto,
            onChanged: (v) => setState(() => _notifyAuto = v),
          ),
          ListTile(
            title: Text(S.t('notify_perm').fill({
              'state': _listenerEnabled ? S.t('granted') : S.t('not_granted')
            })),
            trailing: FilledButton(
              onPressed: () async {
                await NotificationBridge.openListenerSettings();
                await Future.delayed(const Duration(seconds: 1));
                _checkListener();
              },
              child: Text(S.t('go_grant')),
            ),
          ),
          ListTile(
            title: Text(S.t('sync_once')),
            trailing: FilledButton(
              onPressed: () async {
                final n = await NotificationBridge.syncPendingPayments();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('抓到 $n 笔待确认支出（请回首页确认）。')),
                  );
                }
              },
              child: Text(S.t('sync')),
            ),
          ),
          const Divider(),
          Text(S.t('ai_settings'),
              style: Theme.of(context).textTheme.titleMedium),
          const Text(
            '手机直接调用大模型接口，不经过自己的服务器。Key 只存在本机。'
            'OpenAI 兼容接口都可用，例如 DeepSeek：接口地址填 '
            'https://api.deepseek.com/v1 ，模型填 deepseek-chat（纯文本，'
            '拍票识别需要支持图片的模型）。',
          ),
          TextField(
            controller: _baseUrlCtrl,
            decoration: InputDecoration(labelText: S.t('base_url')),
          ),
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'API Key'),
          ),
          TextField(
            controller: _modelCtrl,
            decoration: InputDecoration(labelText: S.t('model_id')),
          ),
          const Divider(),
          Text(S.t('update_section'),
              style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            title: Text(S.t('current_version').fill({'v': _version})),
            trailing: FilledButton(
              onPressed: _checkingUpdate ? null : _checkUpdate,
              child: Text(S.t('check_update')),
            ),
          ),
          if (_updateMessage != null) Text(_updateMessage!),
          if (_downloadProgress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _downloadProgress),
            Text(S.t('downloading')
                .fill({'pct': (_downloadProgress! * 100).toStringAsFixed(0)})),
          ],
          if (_updateInfo != null && _downloadProgress == null) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _downloadAndInstall,
              icon: const Icon(Icons.system_update),
              label: Text(S.t('download_install')),
            ),
            Text(S.t('update_note'),
                style: const TextStyle(color: Colors.grey)),
          ],
          TextButton(
            onPressed: () => UpdateService.openReleasePage(),
            child: Text(S.t('open_release')),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(S.t('save_settings'))),
        ],
      ),
    );
  }
}
