import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import 'finance_category_picker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Formulário de Transação (receita/despesa)
//
// Suporta criação E edição (usado pelo Dashboard para registrar e pelo
// Histórico para editar qualquer transação já cadastrada — ver
// doc/CHANGELOG_HELIX_ATUALIZADO.md, "Integração Dashboard → Histórico").
// Concede +20 XP apenas no registro de uma transação nova.
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _danger = Color(0xFFEF4444);
const _success = Color(0xFF22C55E);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

const int kTransactionXpReward = 20;

/// Abre o formulário de transação como bottom sheet modal.
/// Passe [transaction] para editar um registro existente; omita para criar
/// uma nova transação. Retorna a [FinanceTransaction] resultante, ou null
/// se cancelado.
Future<FinanceTransaction?> showFinanceTransactionSheet(
  BuildContext context, {
  FinanceTransaction? transaction,
}) {
  return showModalBottomSheet<FinanceTransaction>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => FinanceTransactionSheet(transaction: transaction),
  );
}

class FinanceTransactionSheet extends StatefulWidget {
  final FinanceTransaction? transaction;
  const FinanceTransactionSheet({super.key, this.transaction});

  @override
  State<FinanceTransactionSheet> createState() =>
      _FinanceTransactionSheetState();
}

class _FinanceTransactionSheetState extends State<FinanceTransactionSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _amountCtrl;
  late TextEditingController _descriptionCtrl;

  late TransactionType _type;
  late String _category;
  late DateTime _date;
  late bool _isFixed;
  late TransactionStatus _status;

  bool get _isEditing => widget.transaction != null;

  @override
  void initState() {
    super.initState();
    final t = widget.transaction;
    _amountCtrl = TextEditingController(
      text: t != null ? t.amount.toStringAsFixed(2) : '',
    );
    _descriptionCtrl = TextEditingController(text: t?.description ?? '');
    _type = t?.type ?? TransactionType.despesa;
    _category = t?.category ?? kTransactionCategoryEmojis.keys.first;
    _date = t?.date ?? DateTime.now();
    _isFixed = t?.isFixed ?? false;
    _status = t?.status ?? defaultStatusFor(_type);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text.replaceAll(',', '.'));
    final result = FinanceTransaction(
      id: widget.transaction?.id ??
          'tx_${DateTime.now().millisecondsSinceEpoch}',
      type: _type,
      amount: amount,
      category: _category,
      description: _descriptionCtrl.text.trim().isEmpty
          ? null
          : _descriptionCtrl.text.trim(),
      date: _date,
      isFixed: _isFixed,
      status: _status,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: _formKey,
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _textMuted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isEditing ? 'Editar Transação' : 'Nova Transação',
                    style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  _typeSelector(),
                  const SizedBox(height: 14),
                  _field(
                    controller: _amountCtrl,
                    label: 'Valor (R\$)',
                    hint: '0,00',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      if (n == null || n <= 0) return 'Valor inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _categoryDropdown(),
                  const SizedBox(height: 14),
                  _statusDropdown(),
                  const SizedBox(height: 14),
                  _datePicker(),
                  const SizedBox(height: 14),
                  _fixedSwitch(),
                  const SizedBox(height: 14),
                  _field(
                    controller: _descriptionCtrl,
                    label: 'Descrição (opcional)',
                    hint: 'Ex: Supermercado Carrefour – Compras do mês',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        _isEditing
                            ? 'Salvar Alterações'
                            : 'Registrar (+$kTransactionXpReward XP)',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _typeSelector() {
    return Row(
      children: TransactionType.values.map((t) {
        final selected = _type == t;
        final color = t == TransactionType.receita ? _success : _danger;
        final label = t == TransactionType.receita ? 'Receita' : 'Despesa';
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() {
                _type = t;
                if (!statusOptionsFor(_type).contains(_status)) {
                  _status = defaultStatusFor(_type);
                }
              }),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? color.withValues(alpha: 0.18) : _surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: selected ? color : Colors.transparent),
                ),
                child: Text(label,
                    style: TextStyle(
                        color: selected ? color : _textMuted,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal)),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _categoryDropdown() {
    final emoji = kTransactionCategoryEmojis[_category] ?? '💰';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final selected = await showCategoryPickerSheet(
          context,
          scope: FinanceCategoryScope.dashboard,
          builtIn: kTransactionCategoryEmojis,
          currentValue: _category,
        );
        if (selected != null) setState(() => _category = selected);
      },
      child: InputDecorator(
        decoration: _decoration('Categoria'),
        child: Row(
          children: [
            Text('$emoji $_category',
                style: const TextStyle(color: _textPrimary, fontSize: 15)),
            const Spacer(),
            const Icon(Icons.expand_more_rounded, color: _textMuted),
          ],
        ),
      ),
    );
  }

  Widget _statusDropdown() {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final options = statusOptionsFor(_type);
        final selected = await showModalBottomSheet<TransactionStatus>(
          context: context,
          backgroundColor: _bg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (_) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Status',
                        style: TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
                for (final s in options)
                  ListTile(
                    title: Text(s.label,
                        style: TextStyle(
                            color: _statusColor(s),
                            fontWeight: FontWeight.w600)),
                    trailing: s == _status
                        ? Icon(Icons.check_rounded, color: _statusColor(s))
                        : null,
                    onTap: () => Navigator.of(context).pop(s),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
        if (selected != null) setState(() => _status = selected);
      },
      child: InputDecorator(
        decoration: _decoration('Status'),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                  color: _statusColor(_status), shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(_status.label,
                style: TextStyle(
                    color: _statusColor(_status),
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
            const Spacer(),
            const Icon(Icons.expand_more_rounded, color: _textMuted),
          ],
        ),
      ),
    );
  }

  Color _statusColor(TransactionStatus s) {
    switch (s) {
      case TransactionStatus.recebido:
      case TransactionStatus.pago:
        return _success;
      case TransactionStatus.pendente:
        return const Color(0xFFF59E0B);
      case TransactionStatus.atrasado:
        return _danger;
      case TransactionStatus.cancelado:
        return _textMuted;
    }
  }

  Widget _datePicker() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
          builder: (context, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme:
                  const ColorScheme.dark(primary: _accent, surface: _surface2),
            ),
            child: child!,
          ),
        );
        if (picked != null) setState(() => _date = picked);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: _surface2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded,
                color: _textMuted, size: 18),
            const SizedBox(width: 10),
            Text(
              'Data: ${_date.day.toString().padLeft(2, '0')}/'
              '${_date.month.toString().padLeft(2, '0')}/${_date.year}',
              style: const TextStyle(color: _textPrimary, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fixedSwitch() {
    return Row(
      children: [
        Switch(
          value: _isFixed,
          onChanged: (v) => setState(() => _isFixed = v),
          activeColor: _accent,
        ),
        const Text('Despesa Fixa', style: TextStyle(color: _textPrimary)),
      ],
    );
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: _textMuted),
        hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.6)),
        filled: true,
        fillColor: _surface2,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        errorStyle: const TextStyle(color: _danger),
      );

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(color: _textPrimary),
      decoration: _decoration(label, hint: hint),
    );
  }
}
