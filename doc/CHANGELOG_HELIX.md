# CHANGELOG — Rebranding NEXUS → HELIX + Melhorias Finanças

> Baseado em `Auditoria_Projeto_Helix.md` enviado pelo usuário. Este
> documento resume o que foi efetivamente alterado/criado no pacote e o que
> ainda depende de arquivos ausentes (ver `doc/AUDITORIA_PROJETO.md`).

## 1. Rebranding

| Arquivo | Alteração |
|---|---|
| `android/app/src/main/AndroidManifest.xml` | `android:label="nexus"` → `android:label="HELIX"` |
| `android/app/src/main/res/values/colors.xml` | **Novo** — cor `helix_splash_background` (#0B0F14, dark theme) |
| `android/app/src/main/res/drawable/launch_background.xml` | Fundo do splash: branco padrão → `@color/helix_splash_background` |
| `web/index.html` | `<title>`, `apple-mobile-web-app-title` e `description` → HELIX |
| `web/manifest.json` | `name`, `short_name`, `description` → HELIX; cores atualizadas para o design system oficial (#0B0F14 / #3B82F6) |
| `README.md` | Título e descrição atualizados para HELIX |
| `pubspec.yaml` | **Criado** (estava ausente) com `name: helix` e as dependências confirmadas em `pubspec.lock` |
| `test/widget_test.dart` | Import e nomes atualizados para `package:helix` / `HelixApp` / texto `'HELIX'` |
| `doc/doc.txt` (gerador do handoff .docx) | Título de capa, texto de abertura e nome do arquivo de saída atualizados para HELIX |

### Não alterado (decisão consciente)

- **`applicationId` / `namespace` Android** (`com.exemplo.nexus`) e o pacote
  Kotlin (`android/app/src/main/kotlin/com/exemplo/nexus/MainActivity.kt`)
  foram mantidos. Renomear o *package id* exige mover a pasta do Kotlin,
  atualizar `build.gradle.kts` e geralmente gerar uma nova assinatura/app no
  Play Console — não foi pedido explicitamente na auditoria e é uma mudança
  de maior risco. Se desejado, é um próximo passo à parte.
- **Chaves do SharedPreferences** (`nexus_xp`, `nexus_level`,
  `nexus_xp_proximo`, `nexus_shield_ativo`) foram mantidas como estão em
  `doc/doc.txt`. São identificadores internos de armazenamento, não
  branding visível ao usuário — renomeá-las excluiria o progresso de quem já
  usa o app, a menos que se implemente uma migração de dados. Sugestão:
  manter essas chaves e usar um prefixo novo (`helix_*`) apenas em dados
  novos, se e quando o `StorageService` for restaurado.

## 2. Melhorias da Tela Finanças

Como `lib/screens/finance_screen.dart` **não existia** no pacote recebido
(só o `finance_storage_service.dart` estava presente — ver
`doc/AUDITORIA_PROJETO.md`), a tela foi **construída do zero** já com a
estrutura pedida na auditoria, em `lib/screens/finance/`:

| Requisito da auditoria | Implementado em |
|---|---|
| Ordem das abas: Dashboard, Dívidas, Planejar, Histórico | `finance_screen.dart` — `TabController(length: 4, ...)` |
| Remover aba Conquistas | Não existe mais como aba; conquistas desbloqueadas aparecem como chips no Dashboard |
| Histórico na posição da antiga Conquistas | 4ª aba = Histórico |
| Botão "+ Registrar" → "+ Dívida", abrindo formulário direto | `FloatingActionButton.extended` nas abas Dívidas/Histórico → `showFinanceDebtFormSheet()` |
| Histórico permite editar qualquer dívida | Toque em qualquer item de `_HistoryTab` abre `FinanceDebtFormSheet` em modo edição |
| Campos editáveis (instituição, descrição, categoria, valor total, valor pago, vencimento, observações, status) | Todos implementados em `finance_debt_form_sheet.dart` |
| Atualização automática após salvar (Dashboard, Dívidas, gráficos, indicadores, conquistas/XP) | `_openDebtForm()` chama `FinanceStorageService.updateDebt()` → `_loadAll()` → recarrega tudo; conquistas de dívida (`ach_first_debt_paid`, `ach_all_debts_paid`) são verificadas e XP é concedido automaticamente |

### Arquivos novos/alterados nesta rodada

- **Novo** `lib/models/finance_models.dart` — modelos que faltavam por
  completo (`FinanceTransaction`, `SavingsGoal`, `Debt`, `FinanceAchievement`,
  `FinanceXpEvent`, `FinanceHabit`, `FinanceMission`), necessários para o
  `finance_storage_service.dart` sequer compilar.
- **Alterado** `lib/services/finance_storage_service.dart` — adicionados
  `addDebt()`, `updateDebt()` (retorna conquistas desbloqueadas),
  `deleteDebt()` e `_checkDebtAchievements()`.
- **Novo** `lib/screens/finance/finance_debt_form_sheet.dart` — formulário
  de criação/edição de dívida (bottom sheet).
- **Reescrito** `lib/screens/finance/finance_screen.dart` — dashboard,
  dívidas, planejamento (metas + orçamento) e histórico editável.

### O que ainda não foi (e por quê)

- `finance_transaction_sheet.dart` e `finance_goal_sheet.dart` (citados na
  versão anterior de `INTEGRACAO_FINANCE.md`) **não foram recriados** nesta
  rodada — a auditoria enviada não pedia mudanças no registro de
  transações/metas, então preferi não reescrever essas telas sem
  especificação, para não inventar comportamento não solicitado. O
  Dashboard e a aba Planejar já leem os dados de transações/metas
  existentes no storage, mas os formulários de registro dessas duas coisas
  ainda precisam ser (re)criados quando houver escopo definido para eles.
- `lib/main.dart` continua ausente — sem ele, `FinanceScreen` não tem onde
  ser "plugada" na navegação principal do app. Ele precisa importar
  `FinanceScreen` e adicioná-la como uma aba do `BottomNavigationBar`,
  repassando `onFinanceXpEarned` ao `StorageService` principal (mesmo
  padrão já documentado em `doc/INTEGRACAO_FINANCE.md`).

## 3. Resumo de status (helix-v7)

✅ Rebranding aplicado em todos os arquivos que existiam no pacote.
✅ Estrutura de abas e edição de dívidas da tela Finanças implementada
conforme especificado.
⚠️ Segue pendente: `lib/main.dart` e as telas centrais do app
(OpsCenter, Focus, Missions, Profile) e os formulários de
transação/meta — nenhum desses estava no zip original e não fazem parte do
escopo desta auditoria específica.

## 4. Cards de Tempo (helix-v8)

> Aplicado sobre `helix-v7.zip`. Gera `helix-v8.zip`.
> Ver `doc/CHANGELOG_CARDS_DE_TEMPO.md` para o changelog detalhado desta
> rodada.

A barra de seleção de duração da `FocusScreen` (antes: 4 chips fixos —
25/45/60/90 min — mais um chip "Personalizado" que só lembrava os 5
últimos tempos avulsos) foi substituída por um sistema completo de
**Cards de Tempo nomeados e persistentes**:

- **Novo modelo** `lib/models/time_card.dart` — `TimeCard` (nome, minutos,
  criação, último uso, contagem de usos).
- **Novo serviço** `lib/services/time_cards_service.dart` —
  `TimeCardsService`, singleton `ChangeNotifier` que gerencia ordenação,
  persistência (`SharedPreferences`) e expurgo automático de cards não
  utilizados há 30+ dias.
- **Nova tela** `lib/screens/time_cards_history_screen.dart` — lista todos
  os cards cadastrados, inclusive os ocultos da barra principal.
- **Alterado** `lib/screens/focus_screen.dart` — barra superior agora
  mostra 6 cards fixos (5 recentes + "Histórico"); criação de card
  personalizado via diálogo com campo de nome + tempo.
- **Alterado** `lib/services/focus_session_service.dart` — removido o
  mecanismo antigo `recentCustomDurations`/`registerCustomDuration`,
  substituído integralmente pelo `TimeCardsService`.
- **Alterado** `lib/main.dart` — `TimeCardsService.instance.restore()`
  adicionado ao startup, junto de `FocusSessionService.instance.restore()`.
