import 'package:flutter/material.dart';
import '../models/category_card.dart';
import '../services/category_cards_service.dart';
import '../theme/helix_theme.dart';

/// HELIX — Histórico de Cards de Categoria
///
/// Aberta a partir do ícone de relógio na barra superior da FocusScreen
/// (ver changelog "Reestruturação dos Cards da Sessão de Foco", seção
/// "Histórico dos Cards"). Lista todos os cards de categoria personalizados
/// criados pelo usuário, com nome, tempo configurado, data de criação,
/// última utilização e quantidade de utilizações.
///
/// Um toque longo sobre um card exibe a opção de excluí-lo permanentemente
/// (seção "Exclusão Manual de Cards"). Tocar normalmente devolve o card
/// selecionado para a FocusScreen.
class CategoryCardsHistoryScreen extends StatefulWidget {
  const CategoryCardsHistoryScreen({super.key});

  @override
  State<CategoryCardsHistoryScreen> createState() =>
      _CategoryCardsHistoryScreenState();
}

class _CategoryCardsHistoryScreenState
    extends State<CategoryCardsHistoryScreen> {
  final _service = CategoryCardsService.instance;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _delete(CategoryCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HelixColors.surface,
        title: const Text('Excluir card?',
            style: TextStyle(color: HelixColors.textPrimary)),
        content: Text(
          'O card "${card.name}" será removido permanentemente e deixará '
          'de aparecer na lista de categorias.',
          style: const TextStyle(color: HelixColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar',
                style: TextStyle(color: HelixColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir',
                style: TextStyle(color: HelixColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _service.deleteCard(card.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = [..._service.allCards]
      ..sort((a, b) {
        final aRef = a.lastUsedAt ?? a.createdAt;
        final bRef = b.lastUsedAt ?? b.createdAt;
        return bRef.compareTo(aRef);
      });

    return Scaffold(
      backgroundColor: HelixColors.bg,
      appBar: AppBar(
        backgroundColor: HelixColors.bg,
        elevation: 0,
        title: const Text('Histórico de Cards',
            style: TextStyle(color: HelixColors.textPrimary)),
      ),
      body: cards.isEmpty
          ? const Center(
              child: Text('Nenhuma categoria personalizada criada ainda.',
                  style: TextStyle(color: HelixColors.textMuted)),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _cardTile(cards[i]),
            ),
    );
  }

  Widget _cardTile(CategoryCard card) {
    final color = Color(card.colorValue);
    return Material(
      color: HelixColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).pop(card),
        onLongPress: () => _delete(card),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: HelixColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatMinutes(card.minutes)} · criado em '
                      '${_formatDate(card.createdAt)} · usado ${card.useCount}x'
                      '${card.lastUsedAt != null ? ' · último uso em ${_formatDate(card.lastUsedAt!)}' : ' · nunca utilizado'}',
                      style: const TextStyle(
                          color: HelixColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: HelixColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
  }

  static String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }
}
