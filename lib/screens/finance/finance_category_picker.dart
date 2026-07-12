import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import '../../services/finance_storage_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Seletor de Categoria (modal scroll)
//
// Ver especificação "Categorias Personalizadas por Aba": lista as
// categorias embutidas da aba + as personalizadas já criadas nesse mesmo
// escopo, com "+ Nova Categoria" fixo ao final. Reutilizado por
// finance_transaction_sheet.dart, finance_debt_form_sheet.dart e
// finance_house_expense_sheet.dart.
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF141B24);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

/// Abre o seletor de categoria para [scope], com [builtIn] como categorias
/// embutidas (nome → emoji) daquela aba. Retorna o nome escolhido, ou null
/// se cancelado.
Future<String?> showCategoryPickerSheet(
  BuildContext context, {
  required String scope,
  required Map<String, String> builtIn,
  required String currentValue,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _CategoryPickerSheet(
      scope: scope,
      builtIn: builtIn,
      currentValue: currentValue,
    ),
  );
}

class _CategoryPickerSheet extends StatefulWidget {
  final String scope;
  final Map<String, String> builtIn;
  final String currentValue;

  const _CategoryPickerSheet({
    required this.scope,
    required this.builtIn,
    required this.currentValue,
  });

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  List<CustomCategory> _custom = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final custom = await FinanceStorageService.loadCustomCategories(widget.scope);
    if (!mounted) return;
    setState(() {
      _custom = custom;
      _loading = false;
    });
  }

  Future<void> _createCategory() async {
    final result = await showDialog<_NewCategoryResult>(
      context: context,
      builder: (_) => const _NewCategoryDialog(),
    );
    if (result == null) return;
    final created = await FinanceStorageService.addCustomCategory(
      scope: widget.scope,
      name: result.name,
      emoji: result.emoji,
    );
    if (!mounted) return;
    Navigator.of(context).pop(created.name);
  }

  @override
  Widget build(BuildContext context) {
    final builtInEntries = widget.builtIn.entries.toList();
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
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
                child: Row(
                  children: [
                    Text('Categorias',
                        style: TextStyle(
                            color: _textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: _accent))
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final entry in builtInEntries)
                            _tile(
                              name: entry.key,
                              emoji: entry.value,
                              selected: entry.key == widget.currentValue,
                              onTap: () =>
                                  Navigator.of(context).pop(entry.key),
                            ),
                          if (_custom.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
                              child: Divider(color: _surface2, height: 1),
                            ),
                            for (final c in _custom)
                              _tile(
                                name: c.name,
                                emoji: c.emoji,
                                selected: c.name == widget.currentValue,
                                onTap: () =>
                                    Navigator.of(context).pop(c.name),
                              ),
                          ],
                          const Padding(
                            padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
                            child: Divider(color: _surface2, height: 1),
                          ),
                          ListTile(
                            leading: const Icon(Icons.add_rounded,
                                color: _accent),
                            title: const Text('Nova Categoria',
                                style: TextStyle(
                                    color: _accent,
                                    fontWeight: FontWeight.bold)),
                            onTap: _createCategory,
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile({
    required String name,
    required String emoji,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Text(emoji, style: const TextStyle(fontSize: 18)),
      title: Text(name, style: const TextStyle(color: _textPrimary)),
      trailing:
          selected ? const Icon(Icons.check_rounded, color: _accent) : null,
      onTap: onTap,
    );
  }
}

class _NewCategoryResult {
  final String name;
  final String emoji;
  const _NewCategoryResult(this.name, this.emoji);
}

class _NewCategoryDialog extends StatefulWidget {
  const _NewCategoryDialog();

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  final _nameController = TextEditingController();
  String _emoji = kCategoryEmojiChoices.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _nameController.text.trim().isNotEmpty;
    return AlertDialog(
      backgroundColor: _surface,
      title: const Text('Nova Categoria',
          style: TextStyle(color: _textPrimary)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              maxLength: 24,
              style: const TextStyle(color: _textPrimary),
              decoration: InputDecoration(
                hintText: 'Nome da categoria',
                hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.6)),
                filled: true,
                fillColor: _surface2,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            const Text('Ícone',
                style: TextStyle(color: _textMuted, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in kCategoryEmojiChoices)
                  GestureDetector(
                    onTap: () => setState(() => _emoji = e),
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _emoji == e
                            ? _accent.withValues(alpha: 0.18)
                            : _surface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _emoji == e
                              ? _accent
                              : _textMuted.withValues(alpha: 0.15),
                          width: _emoji == e ? 1.5 : 1,
                        ),
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 16)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child:
              const Text('Cancelar', style: TextStyle(color: _textMuted)),
        ),
        TextButton(
          onPressed: isValid
              ? () => Navigator.of(context).pop(
                    _NewCategoryResult(_nameController.text.trim(), _emoji),
                  )
              : null,
          child: const Text('Salvar', style: TextStyle(color: _accent)),
        ),
      ],
    );
  }
}
