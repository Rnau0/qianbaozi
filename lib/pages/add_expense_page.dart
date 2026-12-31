import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../api/chat_client.dart';
import '../config/settings.dart';
import '../db/expense_db.dart';
import '../i18n/strings.dart';
import '../models/expense.dart';

/// 记一笔 / 编辑支出。表单校验：金额必须 > 0，商家不能为空。
/// “拍票识别”：选一张小票 / 账单截图，发给多模态大模型提取金额、商家、日期，
/// 自动填表（需要先在设置页填 API Key；无 Key 时明确提示，不伪造结果）。
class AddExpensePage extends StatefulWidget {
  final AppSettings settings;
  final Expense? existing;
  final VoidCallback? onSaved;
  const AddExpensePage({
    super.key,
    required this.settings,
    this.existing,
    this.onSaved,
  });

  @override
  State<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends State<AddExpensePage> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _merchantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  ExpenseCategory _category = ExpenseCategory.food;
  DateTime _date = DateTime.now();
  bool _ocrBusy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _amountCtrl.text = e.amount.toStringAsFixed(2);
      _merchantCtrl.text = e.merchant;
      _noteCtrl.text = e.note;
      _category = e.category;
      _date = e.date;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _ocrReceipt() async {
    if (!widget.settings.hasAiKey) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请先到设置页填入大模型 API Key，才能用拍票识别。'),
        ),
      );
      return;
    }
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() => _ocrBusy = true);
    try {
      final bytes = await File(file.path).readAsBytes();
      final client = ChatClient(
        baseUrl: widget.settings.aiBaseUrl,
        apiKey: widget.settings.aiApiKey,
        model: widget.settings.aiModel,
      );
      final data = await client.ocrReceipt(base64Encode(bytes));
      if (!mounted) return;
      setState(() {
        final amount = (data['amount'] as num?)?.toDouble();
        if (amount != null) _amountCtrl.text = amount.toStringAsFixed(2);
        _merchantCtrl.text = (data['merchant'] as String?) ?? '';
        _noteCtrl.text = (data['note'] as String?) ?? '';
        final dateStr = data['date'] as String?;
        if (dateStr != null) {
          final parsed = DateTime.tryParse(dateStr);
          if (parsed != null) _date = parsed;
        }
        _category = ExpenseCategory.guessByMerchant(
          '${_merchantCtrl.text}${_noteCtrl.text}',
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已识别，请核对金额和商家后再保存。')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('识别失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _ocrBusy = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text.trim());
    if (_date.isAfter(DateTime.now().add(const Duration(days: 1)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('日期不能是未来。')),
      );
      return;
    }
    final existing = widget.existing;
    final expense = Expense(
      id: existing?.id,
      amount: amount,
      category: _category,
      merchant: _merchantCtrl.text.trim(),
      date: _date,
      note: _noteCtrl.text.trim(),
      source: existing?.source ?? ExpenseSource.manual,
      confirmed: true,
    );
    if (existing == null) {
      await ExpenseDb.insert(expense);
    } else {
      await ExpenseDb.update(expense);
    }
    widget.onSaved?.call();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e?.id == null) return;
    await ExpenseDb.delete(e!.id!);
    widget.onSaved?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? S.t('edit_expense') : S.t('add_one'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: S.t('amount_label'),
                prefixText: '¥ ',
              ),
              validator: (v) {
                final d = double.tryParse((v ?? '').trim());
                if (d == null || d <= 0) return S.t('amount_error');
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _merchantCtrl,
              decoration: InputDecoration(labelText: S.t('merchant_label')),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? S.t('merchant_error') : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ExpenseCategory>(
              initialValue: _category,
              decoration: InputDecoration(labelText: S.t('category_label')),
              items: ExpenseCategory.values
                  .map(
                    (c) => DropdownMenuItem(value: c, child: Text(S.category(c))),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              title: Text('${S.t('date_label')}：${DateFormat('yyyy-MM-dd').format(_date)}'),
              trailing: const Icon(Icons.calendar_today),
              onTap: _pickDate,
            ),
            TextFormField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: S.t('note_label'),
                hintText: S.t('note_hint'),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _ocrBusy ? null : _ocrReceipt,
              icon: const Icon(Icons.camera_alt),
              label: Text(_ocrBusy ? S.t('ocr_busy') : S.t('ocr_button')),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _save,
              child: Text(isEdit ? S.t('save_edit') : S.t('save_record')),
            ),
            if (isEdit) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                child: Text(S.t('delete_expense')),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              '拍票识别需要多模态模型：请在设置页填入支持图片输入的模型，'
              '如 gpt-4o-mini；纯文本模型会报错。识别结果请核对后再保存。',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
