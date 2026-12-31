import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/expense.dart';
import '../utils/date_period.dart';

const List<String> kQuickExpenseLabels = [
  '早餐',
  '午饭',
  '晚饭',
  '交通',
  '买菜',
  '日用',
  '零食饮料',
  '购物',
  '娱乐',
  '医疗',
];

class ExpenseEditorResult {
  const ExpenseEditorResult({
    this.expense,
    this.deleted = false,
  });

  final Expense? expense;
  final bool deleted;
}

class ExpenseEditorSheet extends StatefulWidget {
  const ExpenseEditorSheet({
    super.key,
    this.initialExpense,
    required this.defaultDate,
  });

  final Expense? initialExpense;
  final DateTime defaultDate;

  @override
  State<ExpenseEditorSheet> createState() => _ExpenseEditorSheetState();
}

class _ExpenseEditorSheetState extends State<ExpenseEditorSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  late DateTime _selectedDate;
  String? _errorText;

  bool get _isEditing => widget.initialExpense != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialExpense;
    _amountController = TextEditingController(
      text: existing != null ? formatPlainAmount(existing.amountCents) : '',
    );
    _titleController = TextEditingController(text: existing?.title ?? '');
    _selectedDate = existing?.spentAt ?? widget.defaultDate;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: '选择消费日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  void _save() {
    final cents = parseAmountToCents(_amountController.text);
    if (cents == null) {
      setState(() {
        _errorText = '请输入大于 0 的金额（最多两位小数）';
      });
      return;
    }

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _errorText = '请填写做了什么（例如：午饭、地铁）';
      });
      return;
    }

    final now = DateTime.now();
    final existing = widget.initialExpense;
    final spentAt = isSameDay(_selectedDate, now) && existing == null
        ? now
        : DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            existing?.spentAt.hour ?? now.hour,
            existing?.spentAt.minute ?? now.minute,
          );

    final resultExpense = Expense(
      id: existing?.id,
      title: title,
      amountCents: cents,
      spentAt: spentAt,
      createdAt: existing?.createdAt ?? now,
    );

    Navigator.of(context).pop(ExpenseEditorResult(expense: resultExpense));
  }

  void _delete() {
    Navigator.of(context).pop(const ExpenseEditorResult(deleted: true));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  _isEditing ? '修改记录' : '记一笔',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    '${_selectedDate.year}/${_selectedDate.month}/${_selectedDate.day}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('amount_field'),
              controller: _amountController,
              autofocus: !_isEditing,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: '花了多少钱',
                prefixText: '¥ ',
                hintText: '0.00',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('title_field'),
              controller: _titleController,
              textInputAction: TextInputAction.done,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: '做什么',
                hintText: '例如：午饭、打车、买水果',
                counterText: '',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kQuickExpenseLabels.map((label) {
                final selected = _titleController.text.trim() == label;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _titleController.text = label;
                      _titleController.selection = TextSelection.fromPosition(
                        TextPosition(offset: label.length),
                      );
                      _errorText = null;
                    });
                  },
                );
              }).toList(),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.error,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (_isEditing) ...[
                  OutlinedButton.icon(
                    onPressed: _delete,
                    icon: Icon(Icons.delete_outline, color: colors.error),
                    label: Text(
                      '删除',
                      style: TextStyle(color: colors.error),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('save_expense_button'),
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _isEditing ? '保存修改' : '保存',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
