import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// App 内更新：查 GitHub Releases 最新版，有新版就下载 APK 并调系统安装器。
///
/// 版本约定：Actions 每次构建发布 tag `v1.0.<run_number>`，同时用
/// --build-name=1.0.<run_number> --build-number=<run_number> 打进 APK，
/// 所以比较 tag 末段数字与本机 versionCode 即可判断新旧。
/// 旧包（versionCode=1）第一次检查会提示更新，装上新版后即正常比较。
class UpdateInfo {
  final String tag; // 如 v1.0.31
  final int buildNumber; // tag 末段数字
  final String apkUrl;
  final String releaseUrl;
  const UpdateInfo({
    required this.tag,
    required this.buildNumber,
    required this.apkUrl,
    required this.releaseUrl,
  });
}

class UpdateService {
  static const _channel = MethodChannel('qianbaozi/update');
  static const _apiUrl =
      'https://api.github.com/repos/Rnau0/qianbaozi/releases/latest';
  static const releasePageUrl =
      'https://github.com/Rnau0/qianbaozi/releases/latest';

  /// 本机版本，如 "1.0.31 (31)"。原生端读 PackageInfo。
  static Future<String> currentVersion() async {
    try {
      final v = await _channel.invokeMapMethod<String, dynamic>('getVersion');
      return '${v?['versionName'] ?? '?'} (${v?['versionCode'] ?? '?'})';
    } catch (_) {
      return '?';
    }
  }

  static Future<int> _currentBuildNumber() async {
    try {
      final v = await _channel.invokeMapMethod<String, dynamic>('getVersion');
      return (v?['versionCode'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// 查最新 Release。有新版返回 [UpdateInfo]，已最新返回 null。
  /// 网络失败/超时抛异常，调用方给友好提示 + Release 页面兜底。
  static Future<UpdateInfo?> check() async {
    final resp = await http
        .get(Uri.parse(_apiUrl), headers: {'Accept': 'application/vnd.github+json'})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw HttpException('GitHub API ${resp.statusCode}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final tag = data['tag_name'] as String? ?? '';
    final build = int.tryParse(tag.split('.').last) ?? 0;
    final assets = (data['assets'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final apk = assets.firstWhere(
      (a) => (a['name'] as String? ?? '').endsWith('.apk'),
      orElse: () => <String, dynamic>{},
    );
    final apkUrl = apk['browser_download_url'] as String? ?? '';
    if (build == 0 || apkUrl.isEmpty) {
      throw const FormatException('Release 里没有 APK');
    }
    if (build <= await _currentBuildNumber()) return null;
    return UpdateInfo(
      tag: tag,
      buildNumber: build,
      apkUrl: apkUrl,
      releaseUrl: data['html_url'] as String? ?? releasePageUrl,
    );
  }

  /// 下载 APK 到外部文件目录，[onProgress] 回报 0~1。
  /// 返回本地文件路径。失败抛异常，可重试。
  static Future<String> download(
    UpdateInfo info, {
    required void Function(double progress) onProgress,
  }) async {
    final dir = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/qianbaozi-${info.tag}.apk');
    final req = http.Request('GET', Uri.parse(info.apkUrl));
    final resp = await http.Client()
        .send(req)
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw HttpException('下载失败 ${resp.statusCode}');
    }
    final total = resp.contentLength ?? 0;
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
    } finally {
      await sink.close();
    }
    onProgress(1);
    return file.path;
  }

  /// 调系统安装器安装已下载的 APK（原生端 FileProvider + Intent）。
  static Future<void> install(String apkPath) async {
    await _channel.invokeMethod('installApk', {'path': apkPath});
  }

  /// 用浏览器打开 Release 页面（兜底手动下载）。
  static Future<void> openReleasePage() async {
    await _channel.invokeMethod('openUrl', {'url': releasePageUrl});
  }
}
