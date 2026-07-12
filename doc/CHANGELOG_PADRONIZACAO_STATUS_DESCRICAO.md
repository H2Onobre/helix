# Melhoria — Padronização dos Registros Financeiros (v10.3)

Implementa a especificação **"Padronização dos Registros Financeiros"**:
padroniza os campos **Descrição**, **Categoria** e, principalmente,
**Status** em todo o módulo Financeiro, para facilitar pesquisas, filtros
e a geração de relatórios em PDF.

## 1. Campo "Status" — agora existe em todo tipo de registro

Antes desta melhoria, só **Dívidas** tinham um campo `status` (com apenas
3 valores: `aberto`, `pago`, `atrasado`). Receitas, Despesas e Metas não
tinham status algum.

Agora cada tipo de registro tem seu próprio conjunto fechado de status,
sempre escolhido por **lista suspensa** (nunca digitação livre), conforme
a especificação:

| Tipo de registro | Status disponíveis |
|---|---|
| **Receita** | Recebido · Pendente · Cancelado |
| **Despesa** (Dashboard e Desp. Casa) | Pago · Pendente · Atrasado · Cancelado |
| **Dívida** | Em aberto · Parcialmente paga · Quitada · Atrasada · Cancelada |
| **Planejamento** (Metas) | Planejado · Em andamento · Concluído · Cancelado |

Implementação (`lib/models/finance_models.dart`):

- `TransactionStatus` — novo enum usado por `FinanceTransaction` (Receitas
  e Despesas do Dashboard) e por `HouseExpense` (Desp. Casa). A função
  `statusOptionsFor(TransactionType)` retorna apenas as opções cabíveis
  para Receita ou Despesa.
- `DebtStatus` — expandido de 3 para 5 valores (`aberto`,
  `parcialmentePaga`, `quitada`, `atrasada`, `cancelada`). Registros
  antigos salvos com os nomes anteriores (`pago`, `atrasado`) continuam
  sendo lidos corretamente graças a uma migração automática no
  `fromJson` (`pago` → `quitada`, `atrasado` → `atrasada`).
- `PlanningStatus` — novo enum para Metas de poupança (Planejamento).

Todos os formulários (`finance_transaction_sheet.dart`,
`finance_debt_form_sheet.dart`, `finance_goal_sheet.dart`,
`finance_house_expense_sheet.dart`) ganharam um seletor de Status —
sempre com opções fixas (chips/lista, nunca campo de texto livre), como
recomenda a seção "4. Recomendação de Implementação" da especificação.

Regras automáticas mantidas/adicionadas:

- **Dívida**: se o valor pago atinge o total, o status vira "Quitada"
  automaticamente; se há pagamento parcial (e o usuário não marcou
  manualmente "Atrasada"/"Cancelada"), vira "Parcialmente paga".
- **Meta**: ao atingir o valor alvo (seja editando a meta ou fazendo um
  aporte), o status muda automaticamente para "Concluído".
- **Transação/Despesa Casa cancelada**: deixa de entrar nos totais de
  saldo (Dashboard, Desp. Casa e relatório em PDF) — um lançamento
  cancelado não deveria mais impactar o saldo do período.

## 2. Campo "Descrição" — hints revisados

Os campos de Descrição em todos os formulários (Transação, Dívida, Desp.
Casa) foram atualizados para sugerir o padrão recomendado pela
especificação — **nome do estabelecimento/pessoa/finalidade + detalhe
opcional** — em vez de repetir o nome da Categoria. Exemplos:

- "Supermercado Carrefour – Compras do mês" (categoria: Alimentação)
- "Fatura Banco do Brasil – Parcela 1/5" (categoria: Cartão de Crédito)
- "SANEAGO – Conta de água" (categoria: Água)

## 3. Exibição do Status no Histórico e no relatório PDF

- Todos os cards de Histórico (Transação, Despesa da Casa, Meta e Dívida)
  agora exibem um badge colorido com o Status do registro.
- O relatório em PDF do Histórico (`finance_history_pdf.dart`) já tinha a
  coluna "Status" na tabela; agora ela é preenchida também para Receitas,
  Despesas e Despesas da Casa (antes só Dívidas e Metas preenchiam essa
  coluna).

## Compatibilidade com dados existentes

Nenhuma migração manual é necessária: todo `fromJson` tem um valor padrão
seguro quando o campo `status` não existir no registro salvo (dado
gravado por uma versão anterior do app):

- Receita/Despesa sem `status` → assume "Recebido"/"Pago" (o lançamento já
  estava contemplado nos totais antes desta melhoria, então o
  comportamento de saldo não muda para dados antigos).
- Despesa da Casa sem `status` → assume "Pago", pelo mesmo motivo.
- Meta sem `status` → assume "Planejado".
- Dívida com o `status` salvo no formato antigo (`pago`/`atrasado`) →
  migrada automaticamente para `quitada`/`atrasada`.
