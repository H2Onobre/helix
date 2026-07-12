# Melhorias — Tela Finanças (v10.4)

## 1. Simplificação da Aba "Desp. Casa"

A aba já estava com a nova estrutura de **2 cards fixos** no topo —
**Total de Receitas** e **Total de Despesas** — sempre visíveis, com o
mesmo padrão visual dos demais cards do módulo. Nesta rodada foi
conferido/validado que os totais:

- vêm de `FinanceStorageService.loadHouseSummary()`, somando os
  registros da própria aba (`HouseExpense.type`);
- **desconsideram registros com status "Cancelado"**, conforme a regra
  de status já aplicada ao restante do módulo;
- são recalculados a cada `_loadAll()` — ou seja, atualizam
  automaticamente após qualquer criação, edição, exclusão ou mudança de
  status de um registro na aba.

Nenhuma mudança adicional foi necessária aqui além de confirmar que a
implementação já atendia à especificação.

## 2. Planejamento por Referência Mensal

Esta era a parte que **faltava** — o modal "Orçamento Mensal" ainda
salvava um único limite/meta globais (via `loadBudgetLimit`/
`saveBudgetLimit`, que nem chegaram a ser implementados no serviço,
deixando a tela quebrada). Implementado agora:

- **Novo campo Referência** no modal "Orçamento Mensal" (aba Planejar):
  um seletor de Mês/Ano (sem dia) — toque no card de referência abre uma
  grade com os 12 meses do ano, navegável ano a ano.
- Ao **trocar a referência**, os campos "Limite de gastos" e "Meta de
  economia" são **recarregados automaticamente** com o orçamento já
  salvo daquela competência (ou zerados, se ainda não existir um).
- **Sem duplicidade**: `FinanceStorageService.saveMonthlyBudget`
  substitui o orçamento existente da mesma referência em vez de criar um
  novo — ao reabrir uma referência já cadastrada, o modal avisa
  "Já existe um orçamento para este mês" antes de salvar.
- **Histórico de orçamentos**: a aba Planejar agora lista todas as
  referências já cadastradas (exceto o mês atual, que tem seu próprio
  card em destaque), permitindo comparar meses e reabrir/editar
  competências passadas ou futuras.
- O Dashboard e a aba Gráficos continuam usando apenas o orçamento do
  **mês corrente** (via `FinanceStorageService.findMonthlyBudget`), sem
  mudança de comportamento visual para quem não usa múltiplas
  referências.

### Modelo e armazenamento

- `MonthlyBudget` (`lib/models/finance_models.dart`): `year`, `month`,
  `budgetLimit`, `monthlyGoal`; `id` determinístico por referência
  (`ano-mes`) e `referenceLabel` (ex. "Julho/2026").
- `FinanceStorageService.loadMonthlyBudgets/saveMonthlyBudget/
  findMonthlyBudget`: lista persistida por referência, com **migração
  automática** do antigo orçamento global (se existente) para o mês
  atual na primeira leitura após a atualização — nenhum dado é perdido.
