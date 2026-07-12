import 'package:flutter/material.dart';
import '../../models/finance_models.dart';
import '../../services/finance_storage_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Gerenciamento de Categorias (Configurações → Categorias)
//
// Ver especificação "Gerenciamento de Categorias": lista todas as
// categorias PERSONALIZADAS criadas pelo usuário, agrupadas por aba.
// Categorias embutidas do sistema não aparecem aqui — não podem ser
// renomeadas nem excluídas, apenas as criadas via "+ Nova Categoria".
// ─────────────────────────────────────────────────────────────────────────────

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF141B24);
const _surface2 = Color(0xFF1A2230);
const _accent = Color(0xFF3B82F6);
const _danger = Color(0xFFEF4444);
const _textPrimary = Color(0xFFE8EDF5);
const _textMuted = Color(0xFF5A6A80);

class FinanceCategoriesScreen extends StatefulWidget {
  const FinanceCategoriesScreen({super.key});

  @override
  State<FinanceCategoriesScreen> createState() =>
      _FinanceCategoriesScreenState();
}

class _FinanceCategoriesScreenState extends State<FinanceCategoriesScreen> {
  bool _loading = true;
  List<CustomCategory> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final categories = await FinanceStorageService.loadAllCustomCategories();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _loading = false;
    });
  }

  Future<void> _rename(CustomCategory category) async {
    final ctrl = TextEditingController(text: category.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Renomear categoria',
            style: TextStyle(color: _textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 24,
          style: const TextStyle(color: _textPrimary),
          decoration: const InputDecoration(counterText: ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar', style: TextStyle(color: _textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Salvar', style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || newName == category.name) return;

    await FinanceStorageService.renameCustomCategory(
      id: category.id,
      newName: newName,
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _surface2,
        content: Text('Categoria renomeada.',
            style: TextStyle(color: _textPrimary)),
      ),
    );
  }

  Future<void> _delete(CustomCategory category) async {
    final usage = await FinanceStorageService.countUsageOfCategory(
      scope: category.scope,
      name: category.name,
    );
    if (!mounted) return;
    if (usage > 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surface,
          title: const Text('Não é possível excluir',
              style: TextStyle(color: _textPrimary)),
          content: Text(
            'Esta categoria possui $usage registro(s) vinculado(s) e não '
            'pode ser excluída.',
            style: const TextStyle(color: _textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Entendi', style: TextStyle(color: _accent)),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Excluir categoria?',
            style: TextStyle(color: _textPrimary)),
        content: Text('"${category.name}" será removida permanentemente.',
            style: const TextStyle(color: _textMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: _textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await FinanceStorageService.deleteCustomCategory(category.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final byScope = <String, List<CustomCategory>>{};
    for (final c in _categories) {
      byScope.putIfAbsent(c.scope, () => []).add(c);
    }

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        title: const Text('Categorias', style: TextStyle(color: _textPrimary)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _accent))
          : _categories.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Nenhuma categoria personalizada criada ainda. Elas '
                      'aparecem aqui assim que você criar uma pelo campo '
                      '"Categoria" ao registrar algo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _textMuted),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final scope in FinanceCategoryScope.labels.keys)
                      if (byScope[scope]?.isNotEmpty == true) ...[
                        Text(
                          FinanceCategoryScope.labels[scope]!,
                          style: const TextStyle(
                              color: _textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        for (final c in byScope[scope]!) _categoryTile(c),
                        const SizedBox(height: 20),
                      ],
                  ],
                ),
    );
  }

  Widget _categoryTile(CustomCategory category) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _textMuted.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Text(category.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(category.name,
                  style: const TextStyle(color: _textPrimary, fontSize: 14)),
            ),
            IconButton(
              tooltip: 'Renomear',
              icon: const Icon(Icons.edit_rounded, color: _textMuted, size: 18),
              onPressed: () => _rename(category),
            ),
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded,
                  color: _textMuted, size: 18),
              onPressed: () => _delete(category),
            ),
          ],
        ),
      ),
    );
  }
}
