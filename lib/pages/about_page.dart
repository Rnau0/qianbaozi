import 'package:flutter/material.dart';

/// 关于页：项目说明、隐私说明、课程对应关系。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '钱袋子 AI记账管家 v1.0.0',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text(
                '《软件开发综合实践》（2026秋）期末大作业。'
                'Flutter 记账 App：手动记账、微信/支付宝账单导入、'
                '通知自动记账、票据识别、AI 月报、统计图表。',
              ),
              SizedBox(height: 12),
              Text(
                '隐私：支出、设置、API Key 只存在手机本地（SQLite / '
                'SharedPreferences），账单文件只在本机解析，通知只在本机解析；'
                '只有你主动用 AI 功能时，聚合后的消费数据才会发给你自己填的'
                '大模型服务商。照片只发给你填的模型服务商。',
                style: TextStyle(color: Colors.grey),
              ),
              SizedBox(height: 12),
              Text(
                '形式参考：thiswind/ai_studio（手机直连大模型）与 '
                'thiswind/message_wall（客户端-服务器教学示例）的结构：'
                '首页工具卡、首次引导、设置页本地存 Key、深色模式。',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
