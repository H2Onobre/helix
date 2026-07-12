# HELIX — Módulo Financeiro

> Projeto renomeado de **NEXUS** para **HELIX**. Ver `doc/CHANGELOG_HELIX.md`
> para o resumo completo do rebranding e das melhorias implementadas na tela
> Finanças.

## Arquivos gerados

```
lib/
├── main.dart                                    ← AINDA AUSENTE — ver AUDITORIA_PROJETO.md
├── models/
│   └── finance_models.dart                     ← restaurado nesta rodada
├── services/
│   └── finance_storage_service.dart            ← já existia + updateDebt/deleteDebt novos
└── screens/
    └── finance/
        ├── finance_screen.dart                 ← reescrito com as 4 abas novas
        └── finance_debt_form_sheet.dart         ← NOVO — form de criar/editar dívida
```

### Estrutura de abas da tela Finanças (atualizada)

| Posição | Aba | Observação |
|---|---|---|
| 1 | Dashboard | Saldo do mês, receitas/despesas, total em dívidas, conquistas (inline) |
| 2 | Dívidas | Lista de dívidas em aberto; botão **"+ Dívida"** abre o formulário direto |
| 3 | Planejar | Metas de poupança + orçamento/meta mensal |
| 4 | Histórico | **Antiga posição da aba Conquistas.** Lista todas as dívidas (pagas ou não); toque em qualquer item abre o formulário em modo edição |

A aba **Conquistas** foi removida como aba própria — as conquistas
desbloqueadas continuam existindo (mesmo storage/lógica), mas agora
aparecem como chips dentro do Dashboard.

### Edição de dívidas (aba Histórico)

Campos editáveis: instituição, descrição, categoria, valor total, valor
pago, data de vencimento, observações e status. Ao salvar uma edição,
`FinanceScreen._openDebtForm()`:

1. Persiste a dívida via `FinanceStorageService.updateDebt()`
2. Recarrega Dashboard, Dívidas, indicadores e resumo mensal
3. Verifica e desbloqueia conquistas relacionadas
   (`ach_first_debt_paid`, `ach_all_debts_paid`), concedendo XP
   automaticamente via `onFinanceXpEarned`

---

## Como integrar

### 1. Copiar os arquivos

Copie os arquivos acima para as respectivas pastas do seu projeto Nexus.

### 2. Substituir main.dart

Substitua o `lib/main.dart` original pelo `main.dart` fornecido. A única mudança é:
- Adição do import de `FinanceScreen`
- Nova aba "FINANÇAS" no `BottomNavigationBar`
- Callback `_onFinanceXpEarned` que repassa XP do módulo financeiro ao `StorageService` principal

### 3. Verificar pubspec.yaml

O módulo usa apenas dependências já presentes no projeto:

```yaml
dependencies:
  shared_preferences: ^2.3.2  # já existe
```

Nenhuma nova dependência é necessária.

---

## Funcionalidades implementadas

### Dashboard financeiro (`finance_screen.dart`)

- **Saldo do mês** com barra de orçamento opcional
- **Receitas vs Despesas** em cards lado a lado
- **Streak financeiro** — dias consecutivos com hábitos completados
- **Hábitos diários** — 4 hábitos padrão com sistema de streak individual
- **Metas de poupança** — progress bar visual, aporte direto
- **Missões semanais** — 4 missões com reset automático toda semana
- **Últimas 5 transações** com emoji por categoria

### Registro de transações (`finance_transaction_sheet.dart`)

- Tipo: Receita / Despesa
- 10 categorias com emoji (Alimentação, Transporte, Saúde, Lazer, etc.)
- Campo de valor e descrição opcional
- Concede +20 XP por registro

### Metas de poupança (`finance_goal_sheet.dart`)

- Criar meta com nome, emoji, valor alvo e prazo
- Tela de aporte direto na meta
- Progress bar visual
- Concede +30 XP por aporte

---

## Sistema de gamificação

| Ação                         | XP  |
|------------------------------|-----|
| Registrar transação          | +20 |
| Completar hábito diário      | +15 a +30 |
| Aportar em meta de poupança  | +30 |
| Missão: Contador Diligente   | +120 |
| Missão: Semana no Azul       | +200 |
| Missão: Investidor Iniciante | +150 |
| Missão: Disciplina Total     | +180 |

### Hábitos padrão

| Hábito              | XP  |
|---------------------|-----|
| Registrar Gastos    | +20 |
| Revisão Diária      | +15 |
| Aportar na Meta     | +30 |
| Sem Compras Impulso | +25 |

### Streak financeiro

O streak financeiro é independente do streak de foco. Incrementa a cada dia que o usuário completa pelo menos um hábito financeiro. É exibido com banner 🔥 no topo do dashboard.

---

## Próximos passos sugeridos

- [ ] Gráfico de gastos por categoria (pizza/barras)
- [ ] Relatório mensal exportável
- [ ] Limite de orçamento por categoria
- [ ] Notificação diária para registro de gastos
- [ ] Histórico completo de transações com filtros
- [ ] Conquistas (achievements) financeiras no ProfileScreen
