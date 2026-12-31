import 'package:shared_preferences/shared_preferences.dart';

/// 设置的保存与读取（第二层本地存储：SharedPreferences，键值对）。
/// 参考 ai_studio 的 lib/config/settings.dart：接口地址 / API Key / 模型 ID
/// 只存在手机本地，绝不上传到任何服务器。
/// 对应课程 Web 的 localStorage：简单值直接存，对象必须先 JSON 编码（见
/// lib/services/json_storage.dart 的注释，课程错题的教训）。
class AppSettings {
  static const String _kBudget = 'monthly_budget';
  static const String _kSort = 'default_sort';
  static const String _kDark = 'dark_mode';
  static const String _kNotifyAuto = 'notification_auto_record';
  static const String _kOnboarded = 'onboarded';
  static const String _kBaseUrl = 'ai_base_url';
  static const String _kApiKey = 'ai_api_key';
  static const String _kModel = 'ai_model';
  static const String _kLanguage = 'language';

  final SharedPreferences _prefs;

  AppSettings(this._prefs);

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(prefs);
  }

  // ---- 记账设置 ----
  double get monthlyBudget => _prefs.getDouble(_kBudget) ?? 2000.0;
  Future<void> setMonthlyBudget(double v) => _prefs.setDouble(_kBudget, v);

  /// date_desc | date_asc | amount_desc | amount_asc
  String get defaultSort => _prefs.getString(_kSort) ?? 'date_desc';
  Future<void> setDefaultSort(String v) => _prefs.setString(_kSort, v);

  bool get darkMode => _prefs.getBool(_kDark) ?? false;
  Future<void> setDarkMode(bool v) => _prefs.setBool(_kDark, v);

  bool get onboarded => _prefs.getBool(_kOnboarded) ?? false;
  Future<void> setOnboarded(bool v) => _prefs.setBool(_kOnboarded, v);

  /// 通知自动记账开关。默认关闭：需要用户在设置页明确打开并授权通知读取权限。
  bool get notificationAuto => _prefs.getBool(_kNotifyAuto) ?? false;
  Future<void> setNotificationAuto(bool v) =>
      _prefs.setBool(_kNotifyAuto, v);

  // ---- AI 设置（直连大模型，OpenAI 兼容接口） ----
  /// 默认填 OpenAI 兼容地址的占位；DeepSeek 用户可改为
  /// https://api.deepseek.com/v1 ，模型 deepseek-chat。
  String get aiBaseUrl =>
      _prefs.getString(_kBaseUrl) ?? 'https://api.openai.com/v1';
  Future<void> setAiBaseUrl(String v) => _prefs.setString(_kBaseUrl, v);

  String get aiApiKey => _prefs.getString(_kApiKey) ?? '';
  Future<void> setAiApiKey(String v) => _prefs.setString(_kApiKey, v);

  String get aiModel => _prefs.getString(_kModel) ?? 'gpt-4o-mini';
  Future<void> setAiModel(String v) => _prefs.setString(_kModel, v);

  bool get hasAiKey => aiApiKey.trim().isNotEmpty;

  // ---- 界面语言（zh/th/vi/id，见 lib/i18n/strings.dart） ----
  String get language => _prefs.getString(_kLanguage) ?? 'zh';
  Future<void> setLanguage(String v) => _prefs.setString(_kLanguage, v);
}
