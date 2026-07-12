import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import 'finance_category_picker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Formulário de Dívida (criar / editar)
//
// Usado tanto pelo botão "+ Dívida" (modo criação, abre direto este
// formulário) quanto pela aba Histórico (modo edição de uma dívida
// existente), conforme Auditoria_Projeto_Helix.md.
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF111820);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _danger = Color(0xFFEF4444);
const _success = Color(0xFF22C55E);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

/// Abre o formulário como bottom sheet modal.
/// Se [debt] for nulo, abre em modo de criação ("+ Dívida").
/// Retorna o [Debt] criado/editado, ou null se cancelado.
Future<Debt?> showFinanceDebtFormSheet(
  BuildContext context, {
  Debt? debt,
}) {
  return showModalBottomSheet<Debt>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => FinanceDebtFormSheet(debt: debt),
  );
}

class FinanceDebtFormSheet extends StatefulWidget {
  final Debt? debt;
  const FinanceDebtFormSheet({super.key, this.debt});

  @override
  State<FinanceDebtFormSheet> createState() => _FinanceDebtFormSheetState();
}

class _FinanceDebtFormSheetState extends State<FinanceDebtFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _institutionCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _totalCtrl;
  late TextEditingController _paidCtrl;
  late TextEditingController _notesCtrl;

  late String _category;
  late DateTime _dueDate;
  late DebtStatus _status;

  bool get _isEditing => widget.debt != null;

  @override
  void initState() {
    super.initState();
    final d = widget.debt;
    _institutionCtrl = TextEditingController(text: d?.institution ?? '');
    _descriptionCtrl = TextEditingController(text: d?.description ?? '');
    _totalCtrl =
        TextEditingController(text: d != null ? _fmtNum(d.totalAmount) : '');
    _paidCtrl =
        TextEditingController(text: d != null ? _fmtNum(d.paidAmount) : '0');
    _notesCtrl = TextEditingController(text: d?.notes ?? '');
    _category = d?.category ?? kDebtCategoriesSugeridas.first;
    _dueDate = d?.dueDate ?? DateTime.now().add(const Duration(days: 30));
    _status = d?.status ?? DebtStatus.aberto;
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _institutionCtrl.dispose();
    _descriptionCtrl.dispose();
    _totalCtrl.dispose();
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _accent,
            surface: _surface2,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final total = double.parse(_totalCtrl.text.replaceAll(',', '.'));
    final paid = double.tryParse(_paidCtrl.text.replaceAll(',', '.')) ?? 0;

    // Status automático: se o valor pago cobre o total, a dívida está
    // sempre quitada. Caso contrário, respeita uma escolha manual de
    // "Atrasada" ou "Cancelada"; do contrário, deriva Aberto/Parcialmente
    // paga a partir do valor já pago.
    var status = _status;
    if (total > 0 && paid >= total) {
      status = DebtStatus.quitada;
    } else if (status != DebtStatus.atrasada &&
        status != DebtStatus.cancelada) {
      status = paid > 0 ? DebtStatus.parcialmentePaga : DebtStatus.aberto;
    }

    final result = Debt(
      id: widget.debt?.id ??
          'debt_${DateTime.now().millisecondsSinceEpoch}',
      institution: _institutionCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      category: _category,
      totalAmount: total,
      paidAmount: paid,
      dueDate: _dueDate,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      status: status,
    );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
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
                    _isEditing ? 'Editar Dívida' : 'Nova Dívida',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _field(
                    controller: _institutionCtrl,
                    label: 'Instituição',
                    hint: 'Ex: Banco XYZ, Loja ABC',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 14),
                  _field(
                    controller: _descriptionCtrl,
                    label: 'Descrição',
                    hint: 'Ex: Fatura Banco do Brasil – Parcela 1/5',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 14),
                  _dropdownCategory(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          controller: _totalCtrl,
                          label: 'Valor total',
                          hint: '0,00',
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          validator: (v) {
                            final n = double.tryParse(
                                (v ?? '').replaceAll(',', '.'));
                            if (n == null || n <= 0) return 'Valor inválido';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          controller: _paidCtrl,
                          label: 'Valor pago',
                          hint: '0,00',
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          validator: (v) {
                            final n = double.tryParse(
                                (v ?? '').replaceAll(',', '.'));
                            if (n == null || n < 0) return 'Valor inválido';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _dueDatePicker(),
                  const SizedBox(height: 14),
                  _statusSelector(),
                  const SizedBox(height: 14),
                  _field(
                    controller: _notesCtrl,
                    label: 'Observações',
                    hint: 'Opcional',
                    maxLines: 3,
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
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _isEditing ? 'Salvar Alterações' : 'Cadastrar Dívida',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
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
      decoration: InputDecoration(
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
      ),
    );
  }

  Widget _dropdownCategory() {
    const emoji = '📌';
    final builtIn = <String, String>{
      for (final c in kDebtCategoriesSugeridas) c: emoji,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final selected = await showCategoryPickerSheet(
          context,
          scope: FinanceCategoryScope.dividas,
          builtIn: builtIn,
          currentValue: _category,
        );
        if (selected != null) setState(() => _category = selected);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Categoria',
          labelStyle: const TextStyle(color: _textMuted),
          filled: true,
          fillColor: _surface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            Text(_category,
                style: const TextStyle(color: _textPrimary, fontSize: 15)),
            const Spacer(),
            const Icon(Icons.expand_more_rounded, color: _textMuted),
          ],
        ),
      ),
    );
  }

  Widget _dueDatePicker() {
    return InkWell(
      onTap: _pickDueDate,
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
              'Vencimento: ${_dueDate.day.toString().padLeft(2, '0')}/'
              '${_dueDate.month.toString().padLeft(2, '0')}/${_dueDate.year}',
              style: const TextStyle(color: _textPrimary, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: DebtStatus.values.map((s) {
        final selected = _status == s;
        final color = switch (s) {
          DebtStatus.quitada => _success,
          DebtStatus.parcialmentePaga => _accent,
          DebtStatus.atrasada => _danger,
          DebtStatus.cancelada => _textMuted,
          DebtStatus.aberto => _accent,
        };
        return InkWell(
          onTap: () => setState(() => _status = s),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.18) : _surface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? color : Colors.transparent,
              ),
            ),
            child: Text(
              s.label,
              style: TextStyle(
                color: selected ? color : _textMuted,
                fontWeight:
                    selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
