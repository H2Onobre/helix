import 'package:flutter/material.dart';
import '../../models/finance_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Formulário de Meta de Poupança
//
// Duas telas neste arquivo:
//   • FinanceGoalSheet — cria OU edita uma meta (usada pelo Dashboard/
//     Planejar para criar e pelo Histórico para editar — ver
//     doc/CHANGELOG_HELIX_ATUALIZADO.md, "Integração Planejar → Histórico").
//   • _FinanceGoalContributionSheet — aporte rápido em uma meta existente,
//     concede +30 XP (fluxo já usado pela aba Planejar).
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _danger = Color(0xFFEF4444);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

const int kGoalContributionXpReward = 30;

const List<String> kGoalEmojiSuggestions = [
  '🎯', '🏠', '🚗', '✈️', '💍', '🎓', '💻', '🏥'
];

/// Abre o formulário de meta. Passe [goal] para editar uma meta existente
/// (inclusive ajustar manualmente o valor atual); omita para criar uma
/// meta nova. Retorna a [SavingsGoal] resultante, ou null se cancelado.
Future<SavingsGoal?> showFinanceGoalSheet(
  BuildContext context, {
  SavingsGoal? goal,
}) {
  return showModalBottomSheet<SavingsGoal>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => FinanceGoalSheet(goal: goal),
  );
}

/// Abre a tela de aporte direto em uma meta existente. Retorna o novo
/// [SavingsGoal] atualizado (com `currentAmount` incrementado), ou null
/// se cancelado.
Future<SavingsGoal?> showFinanceGoalContributionSheet(
  BuildContext context, {
  required SavingsGoal goal,
}) {
  return showModalBottomSheet<SavingsGoal>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _FinanceGoalContributionSheet(goal: goal),
  );
}

class FinanceGoalSheet extends StatefulWidget {
  final SavingsGoal? goal;
  const FinanceGoalSheet({super.key, this.goal});

  @override
  State<FinanceGoalSheet> createState() => _FinanceGoalSheetState();
}

class _FinanceGoalSheetState extends State<FinanceGoalSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _targetCtrl;
  late TextEditingController _currentCtrl;
  String _emoji = kGoalEmojiSuggestions.first;
  DateTime? _deadline;
  late PlanningStatus _status;

  bool get _isEditing => widget.goal != null;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _nameCtrl = TextEditingController(text: g?.name ?? '');
    _targetCtrl = TextEditingController(
      text: g != null ? g.targetAmount.toStringAsFixed(2) : '',
    );
    _currentCtrl = TextEditingController(
      text: g != null ? g.currentAmount.toStringAsFixed(2) : '0',
    );
    _emoji = g?.emoji ?? kGoalEmojiSuggestions.first;
    _deadline = g?.deadline;
    _status = g?.status ?? PlanningStatus.planejado;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _currentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme:
              const ColorScheme.dark(primary: _accent, surface: _surface2),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final target = double.parse(_targetCtrl.text.replaceAll(',', '.'));
    final current =
        double.tryParse(_currentCtrl.text.replaceAll(',', '.')) ?? 0;
    // Se o valor já guardado atingiu o alvo e o usuário não escolheu
    // manualmente "Cancelado", a meta é considerada concluída.
    var status = _status;
    if (target > 0 &&
        current >= target &&
        status != PlanningStatus.cancelado) {
      status = PlanningStatus.concluido;
    } else if (status == PlanningStatus.concluido && current < target) {
      status = PlanningStatus.emAndamento;
    }
    final result = SavingsGoal(
      id: widget.goal?.id ?? 'goal_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameCtrl.text.trim(),
      emoji: _emoji,
      targetAmount: target,
      currentAmount: current.clamp(0, target).toDouble(),
      deadline: _deadline,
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
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Container(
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
                  _isEditing ? 'Editar Meta' : 'Nova Meta de Poupança',
                  style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                _emojiSelector(),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: _textPrimary),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  decoration: _decoration('Nome da meta',
                      hint: 'Ex: Viagem, Reserva de emergência'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _targetCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _textPrimary),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    if (n == null || n <= 0) return 'Valor inválido';
                    return null;
                  },
                  decoration: _decoration('Valor alvo', hint: '0,00'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _currentCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _textPrimary),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    if (n == null || n < 0) return 'Valor inválido';
                    return null;
                  },
                  decoration: _decoration('Valor já guardado', hint: '0,00'),
                ),
                const SizedBox(height: 14),
                _deadlinePicker(),
                const SizedBox(height: 14),
                _statusSelector(),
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
                      _isEditing ? 'Salvar Alterações' : 'Criar Meta',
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
        ),
      ),
    );
  }

  Widget _emojiSelector() {
    return Wrap(
      spacing: 8,
      children: kGoalEmojiSuggestions.map((e) {
        final selected = e == _emoji;
        return GestureDetector(
          onTap: () => setState(() => _emoji = e),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected ? _accent.withValues(alpha: 0.2) : _surface2,
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: selected ? _accent : Colors.transparent),
            ),
            child: Text(e, style: const TextStyle(fontSize: 20)),
          ),
        );
      }).toList(),
    );
  }

  Widget _deadlinePicker() {
    return InkWell(
      onTap: _pickDeadline,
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
              _deadline == null
                  ? 'Sem prazo definido'
                  : 'Prazo: ${_deadline!.day.toString().padLeft(2, '0')}/'
                      '${_deadline!.month.toString().padLeft(2, '0')}/${_deadline!.year}',
              style: const TextStyle(color: _textPrimary, fontSize: 15),
            ),
            const Spacer(),
            if (_deadline != null)
              IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: _textMuted, size: 18),
                onPressed: () => setState(() => _deadline = null),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusSelector() {
    Color colorOf(PlanningStatus s) {
      switch (s) {
        case PlanningStatus.planejado:
          return _accent;
        case PlanningStatus.emAndamento:
          return const Color(0xFFF59E0B);
        case PlanningStatus.concluido:
          return const Color(0xFF22C55E);
        case PlanningStatus.cancelado:
          return _textMuted;
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: PlanningStatus.values.map((s) {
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
}

class _FinanceGoalContributionSheet extends StatefulWidget {
  final SavingsGoal goal;
  const _FinanceGoalContributionSheet({required this.goal});

  @override
  State<_FinanceGoalContributionSheet> createState() =>
      _FinanceGoalContributionSheetState();
}

class _FinanceGoalContributionSheetState
    extends State<_FinanceGoalContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text.replaceAll(',', '.'));
    final newAmount = widget.goal.currentAmount + amount;
    final reachedTarget = widget.goal.targetAmount > 0 &&
        newAmount >= widget.goal.targetAmount;
    Navigator.of(context).pop(widget.goal.copyWith(
      currentAmount: newAmount,
      status: reachedTarget
          ? PlanningStatus.concluido
          : (widget.goal.status == PlanningStatus.planejado
              ? PlanningStatus.emAndamento
              : widget.goal.status),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Form(
          key: _formKey,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                Text('${widget.goal.emoji}  Aportar em ${widget.goal.name}',
                    style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  'Atual: R\$ ${widget.goal.currentAmount.toStringAsFixed(2)} '
                  'de R\$ ${widget.goal.targetAmount.toStringAsFixed(2)}',
                  style: const TextStyle(color: _textMuted, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amountCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _textPrimary),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    if (n == null || n <= 0) return 'Valor inválido';
                    return null;
                  },
                  decoration: _decoration('Valor do aporte', hint: '0,00'),
                ),
                const SizedBox(height: 20),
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
                    child: const Text(
                      'Aportar (+$kGoalContributionXpReward XP)',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
