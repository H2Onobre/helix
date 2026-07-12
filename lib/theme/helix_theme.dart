import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Design System
// Fonte: doc/doc.txt, seção 8 (Design System)
// ─────────────────────────────────────────────────────────────────────────────

class HelixColors {
  HelixColors._();

  static const bg = Color(0xFF0B0F14);
  static const surface = Color(0xFF111820);
  static const surface2 = Color(0xFF1A2230);
  static const accent = Color(0xFF3B82F6);
  static const gold = Color(0xFFFFBB33);
  static const success = Color(0xFF22C55E);
  static const danger = Color(0xFFEF4444);
  static const purple = Color(0xFF8B5CF6);
  static const textPrimary = Color(0xFFE8EDF5);
  static const textMuted = Color(0xFF5A6A80);
  static const textDim = Color(0xFF3A4A60);
}

/// Categorias de foco disponíveis (seção 8.2).
enum FocusCategory { concurso, trabalho, cnh, leitura, descanso }

extension FocusCategoryX on FocusCategory {
  /// Nome exibido na UI e usado como chave (com espaços) na doc original.
  String get label {
    switch (this) {
      case FocusCategory.concurso:
        return 'Concurso Público';
      case FocusCategory.trabalho:
        return 'Trabalho';
      case FocusCategory.cnh:
        return 'CNH';
      case FocusCategory.leitura:
        return 'Leitura';
      case FocusCategory.descanso:
        return 'Descanso Estratégico';
    }
  }

  /// Chave segura para uso em SharedPreferences (espaços → underscore).
  String get storageKey => label.replaceAll(' ', '_');

  Color get color {
    switch (this) {
      case FocusCategory.concurso:
        return const Color(0xFF6366F1);
      case FocusCategory.trabalho:
        return HelixColors.accent;
      case FocusCategory.cnh:
        return const Color(0xFFF59E0B);
      case FocusCategory.leitura:
        return const Color(0xFF10B981);
      case FocusCategory.descanso:
        return HelixColors.purple;
    }
  }

  IconData get icon {
    switch (this) {
      case FocusCategory.concurso:
        return Icons.school_rounded;
      case FocusCategory.trabalho:
        return Icons.work_rounded;
      case FocusCategory.cnh:
        return Icons.directions_car_rounded;
      case FocusCategory.leitura:
        return Icons.menu_book_rounded;
      case FocusCategory.descanso:
        return Icons.self_improvement_rounded;
    }
  }

  /// Bônus de 30% de XP (seção 4.1) para Concurso Público e CNH.
  bool get hasXpBonus =>
      this == FocusCategory.concurso || this == FocusCategory.cnh;
}

/// Cor do streak conforme a quantidade de dias (seção 5.3).
Color streakColor(int streak) {
  if (streak >= 30) return HelixColors.danger;
  if (streak >= 14) return const Color(0xFFFFA726); // orangeAccent
  if (streak >= 7) return const Color(0xFFFFEE58); // yellowAccent
  return const Color(0xFF64FFDA); // tealAccent
}

/// Título do nível conforme a faixa (seção 4.4).
String levelTitle(int level) {
  if (level <= 2) return 'Recruta';
  if (level <= 5) return 'Operador';
  if (level <= 9) return 'Especialista';
  if (level <= 14) return 'Agente Veterano';
  return 'Mestre HELIX';
}
