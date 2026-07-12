import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import 'finance_category_picker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Formulário de Despesa da Casa (aba "Desp. Casa")
//
// Mesmo padrão visual/estrutural de finance_transaction_sheet.dart — ver
// especificação "Módulo Financeiro – Nova Aba 'Desp. Casa'", seção 2:
// campos mínimos Categoria, Descrição, Valor, Data e Observação
// (opcional). Suporta criação E edição (usado pela própria aba e pelo
// Histórico).
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _success = Color(0xFF22C55E);
const _danger = Color(0xFFEF4444);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

/// Abre o formulário de despesa da casa como bottom sheet modal. Passe
/// [expense] para editar um registro existente; omita para criar um novo.
/// Retorna a [HouseExpense] resultante, ou null se cancelado.
Future<HouseExpense?> showFinanceHouseExpenseSheet(
  BuildContext context, {
  HouseExpense? expense,
}) {
  return showModalBottomSheet<HouseExpense>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => FinanceHouseExpenseSheet(expense: expense),
  );
}

class FinanceHouseExpenseSheet extends StatefulWidget {
  final HouseExpense? expense;
  const FinanceHouseExpenseSheet({super.key, this.expense});

  @override
  State<FinanceHouseExpenseSheet> createState() =>
      _FinanceHouseExpenseSheetState();
}

class _FinanceHouseExpenseSheetState extends State<FinanceHouseExpenseSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _amountCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _noteCtrl;

  late TransactionType _type;
  late String _category;
  late DateTime _date;
  late TransactionStatus _status;

  bool get _isEditing => widget.expense != null;

  Map<String, String> get _categoryEmojis => _type == TransactionType.receita
      ? kHouseIncomeCategoryEmojis
      : kHouseExpenseCategoryEmojis;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    _amountCtrl = TextEditingController(
      text: e != null ? e.amount.toStringAsFixed(2) : '',
    );
    _descriptionCtrl = TextEditingController(text: e?.description ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _type = e?.type ?? TransactionType.despesa;
    _category = e?.category ?? _categoryEmojis.keys.first;
    _date = e?.date ?? DateTime.now();
    _status = e?.status ?? defaultStatusFor(_type);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descriptionCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text.replaceAll(',', '.'));
    final result = HouseExpense(
      id: widget.expense?.id ??
          'house_${DateTime.now().millisecondsSinceEpoch}',
      type: _type,
      category: _category,
      description: _descriptionCtrl.text.trim(),
      amount: amount,
      date: _date,
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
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
        initialChildSize: 0.72,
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
                    _isEditing
                        ? 'Editar Registro (Casa)'
                        : 'Novo Registro (Casa)',
                    style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  _typeSelector(),
                  const SizedBox(height: 14),
                  _categoryDropdown(),
                  const SizedBox(height: 14),
                  _field(
                    controller: _descriptionCtrl,
                    label: 'Descrição',
                    hint: _type == TransactionType.receita
                        ? 'Ex: Reembolso – Divisão de contas com Ana'
                        : 'Ex: SANEAGO – Conta de água',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Informe uma descrição'
                        : null,
                  ),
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
                  _statusSelector(),
                  const SizedBox(height: 14),
                  _datePicker(),
                  const SizedBox(height: 14),
                  _field(
                    controller: _noteCtrl,
                    label: 'Observação (opcional)',
                    hint: 'Ex: Conta com atraso',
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
                            : (_type == TransactionType.receita
                                ? 'Registrar Receita'
                                : 'Registrar Despesa'),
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
        final label = t == TransactionType.receita ? 'Receita' : 'Despesa';
        final color = t == TransactionType.receita ? _success : _danger;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
                right: t == TransactionType.receita ? 8 : 0),
            child: InkWell(
              onTap: () => setState(() {
                _type = t;
                // A categoria e o status só fazem sentido dentro do
                // conjunto do novo tipo — ver `statusOptionsFor` e os
                // mapas de categoria de Receita/Despesa da Casa.
                _category = _categoryEmojis.keys.first;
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
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? color : _textMuted,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _categoryDropdown() {
    final emoji = _categoryEmojis[_category] ?? '📦';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final selected = await showCategoryPickerSheet(
          context,
          scope: FinanceCategoryScope.despCasa,
          builtIn: _categoryEmojis,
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

  Widget _statusSelector() {
    Color colorOf(TransactionStatus s) {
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

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: statusOptionsFor(_type).map((s) {
        final selected = _status == s;
        final color = colorOf(s);
        return InkWell(
          onTap: () => setState(() => _status = s),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.18) : _surface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? color : Colors.transparent),
            ),
            child: Text(
              s.label,
              style: TextStyle(
                color: selected ? color : _textMuted,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ),
        );
      }).toList(),
    );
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
