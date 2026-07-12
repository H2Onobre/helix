import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HELIX — Relatório PDF do Histórico
//
// Ver especificação "Exportação de PDF pelo Histórico": a exportação foi
// movida da aba Desp. Casa para a aba Histórico e passa a considerar
// exatamente os registros exibidos após a aplicação dos filtros (período,
// categoria, tipo de registro, referência), refletindo fielmente o
// resultado da pesquisa realizada pelo usuário.
// ─────────────────────────────────────────────────────────────────────────────

String _formatCurrency(double value) =>
    '${value < 0 ? '-' : ''}R\$ ${value.abs().toStringAsFixed(2)}';

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String _formatDateTime(DateTime date) =>
    '${_formatDate(date)} ${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// Um registro normalizado do Histórico, pronto para entrar no relatório —
/// independente de ser uma transação, dívida, meta ou despesa da casa.
class HistoryPdfEntry {
  final String kind;
  final String description;
  final String category;
  final DateTime date;
  final String valueLabel;

  /// Valor com sinal (positivo = entrada, negativo = saída) usado nos
  /// totais consolidados; `null` para registros puramente informativos
  /// (ex.: dívida em aberto ainda não paga, meta de poupança), que entram
  /// na listagem mas não impactam o saldo do período.
  final double? balanceImpact;
  final String? statusLabel;

  HistoryPdfEntry({
    required this.kind,
    required this.description,
    required this.category,
    required this.date,
    required this.valueLabel,
    this.balanceImpact,
    this.statusLabel,
  });
}

/// Gera o relatório em PDF do Histórico e abre o preview/compartilhamento
/// nativo do dispositivo. [entries] deve conter exatamente os registros
/// já filtrados que estão sendo exibidos na tela. [periodLabel] e
/// [filterLabels] documentam os filtros aplicados no momento da geração.
Future<void> exportHistoryPdf({
  required List<HistoryPdfEntry> entries,
  required String periodLabel,
  required Map<String, String> filterLabels,
}) async {
  final doc = pw.Document();
  final now = DateTime.now();

  double receitas = 0;
  double despesas = 0;
  for (final e in entries) {
    final impact = e.balanceImpact;
    if (impact == null) continue;
    if (impact >= 0) {
      receitas += impact;
    } else {
      despesas += -impact;
    }
  }
  final saldoFinal = receitas - despesas;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('HELIX',
              style: pw.TextStyle(
                  fontSize: 10,
                  color: PdfColor.fromHex('#FFBB33'),
                  fontWeight: pw.FontWeight.bold)),
          pw.Text('Relatório do Histórico',
              style: pw.TextStyle(
                  fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 12),
        ],
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Página ${context.pageNumber} de ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      build: (context) => [
        // ── Período e filtros aplicados ──────────────────────────────────
        pw.Text('Período selecionado',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        pw.Text(periodLabel,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 10),
        pw.Text('Filtros utilizados',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        pw.SizedBox(height: 4),
        pw.Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final entry in filterLabels.entries)
              pw.Text('${entry.key}: ${entry.value}',
                  style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text('Gerado em: ${_formatDateTime(now)}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        pw.SizedBox(height: 18),

        // ── Listagem completa dos registros filtrados ────────────────────
        pw.Text('Registros (${entries.length})',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        if (entries.isEmpty)
          pw.Text('Nenhum registro corresponde aos filtros selecionados.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey600))
        else
          pw.TableHelper.fromTextArray(
            headers: ['Tipo', 'Descrição', 'Categoria', 'Data', 'Valor', 'Status'],
            data: [
              for (final e in entries)
                [
                  e.kind,
                  e.description,
                  e.category.isEmpty ? '—' : e.category,
                  _formatDate(e.date),
                  e.valueLabel,
                  e.statusLabel ?? '—',
                ],
            ],
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFF3B82F6)),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerLeft,
            },
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          ),
        pw.SizedBox(height: 20),

        // ── Totais consolidados e saldo final ────────────────────────────
        pw.Divider(),
        pw.SizedBox(height: 8),
        pw.Text('Totais Consolidados',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        _summaryRow('Total de entradas', _formatCurrency(receitas)),
        _summaryRow('Total de saídas', _formatCurrency(despesas)),
        _summaryRow('Saldo final do período', _formatCurrency(saldoFinal)),
        _summaryRow('Quantidade de registros', '${entries.length}'),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename:
        'helix_historico_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.pdf',
  );
}

pw.Widget _summaryRow(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 11)),
          pw.Text(value,
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
