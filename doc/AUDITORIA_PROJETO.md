# NEXUS — Auditoria do Pacote `nexus-v3-web-fixed`

> Documento gerado a partir da análise do arquivo `nexus-v3-web-fixed_1.zip`.
> Objetivo: mapear o que **realmente existe** no pacote vs. o que a documentação
> interna (`doc/doc.txt` e `doc/INTEGRACAO_FINANCE.md`) descreve como escopo do projeto.

---

## 1. Resumo executivo

O NEXUS é um app Flutter de produtividade gamificada (foco + XP + streaks + missões),
com um módulo financeiro adicional. A documentação presente no pacote (`doc.txt`)
descreve um app completo em 3 fases + um módulo financeiro (Fase 4, implícita).

**Porém, o conteúdo real do zip contém apenas o "esqueleto" de plataforma
(Android, Linux, Windows, Web) e a documentação — o código-fonte Dart da
aplicação está, em sua maior parte, ausente.**

| Item | Esperado (segundo a doc) | Presente no zip |
|---|---|---|
| `pubspec.yaml` | Sim (dependências: shared_preferences, confetti, cupertino_icons) | ❌ **Ausente** |
| `lib/main.dart` | Entry point + `NexusShell` | ❌ **Ausente** |
| `lib/screens/*.dart` (6 telas) | ops_center, focus, missions, profile, overlay, finance* | ❌ **Ausente** |
| `lib/models/finance_models.dart` | Modelos do módulo financeiro | ❌ **Ausente** (mas é importado por `finance_storage_service.dart`) |
| `lib/services/storage_service.dart` | Wrapper principal do SharedPreferences | ❌ **Ausente** |
| `lib/services/finance_storage_service.dart` | Storage do módulo financeiro | ✅ Presente (263 linhas) |
| `lib/services/notification_service.dart` | — | ⚠️ Presente, mas **vazio (0 bytes)** |
| Pastas de plataforma (`android/`, `linux/`, `windows/`, `web/`) | Scaffolding padrão Flutter | ✅ Presentes e completas |
| `ios/`, `macos/` | Citadas em `.metadata` | ❌ **Ausentes** |
| `test/widget_test.dart` | Smoke test | ✅ Presente, mas referencia `NexusApp` de um `main.dart` inexistente |

**Conclusão prática: este pacote, sozinho, não compila.** Faltam o
`pubspec.yaml` e praticamente todo o diretório `lib/` — que é onde vive a
lógica de negócio do app (telas, modelos, XP, streak, missões).

---

## 2. O que está funcional no pacote

### 2.1 Scaffolding de plataforma
As pastas `android/`, `linux/`, `windows/` e `web/` estão completas e
íntegras — ícones, manifests, Gradle/CMake, `AndroidManifest.xml`,
`index.html`, `manifest.json`, etc. Isso indica que o projeto foi criado
corretamente via `flutter create`, e depois o `.zip` foi montado **excluindo
a pasta `lib/` quase inteira** (só sobrou o subdiretório `services/`).

### 2.2 `lib/services/finance_storage_service.dart`
Implementação completa de persistência via `SharedPreferences` para o
módulo financeiro, cobrindo:

- Transações (CRUD simplificado: carregar, salvar, deletar)
- Metas de poupança (`SavingsGoal`)
- Dívidas (`Debt`)
- Conquistas financeiras (9 conquistas padrão com merge de novos ids)
- Eventos de XP (histórico limitado a 100 itens)
- Hábitos diários (4 hábitos padrão)
- Missões semanais financeiras (6 missões padrão)
- Streak financeiro (contagem + última data)
- Limite de orçamento mensal e meta mensal de economia
- Resumo mensal (receitas, despesas, saldo, gastos fixos vs. variáveis)
- Contagem de transações da semana atual

Esse arquivo **depende de `lib/models/finance_models.dart`**, que não está
no zip. Sem esse arquivo de modelos (`FinanceTransaction`, `SavingsGoal`,
`Debt`, `FinanceAchievement`, `FinanceXpEvent`, `FinanceHabit`,
`FinanceMission`, `TransactionType`), o serviço não compila.

### 2.3 Documentação (`doc/`)
- **`doc/doc.txt`**: na verdade um script Node.js (usa o pacote `docx`) que
  gera um documento Word (`NEXUS_Handoff_Document.docx`) de handoff técnico
  completo — arquitetura, chaves do SharedPreferences, fórmulas de XP,
  sistema de streak/shield, missões, conquistas, design system, dependências
  e histórico de commits. É a fonte mais rica de informação sobre o app
  *como ele deveria ser*.
- **`doc/INTEGRACAO_FINANCE.md`**: guia de integração do módulo financeiro,
  listando os arquivos que deveriam ser adicionados (`main.dart` atualizado,
  `finance_models.dart`, `finance_storage_service.dart`,
  `finance_screen.dart`, `finance_transaction_sheet.dart`,
  `finance_goal_sheet.dart`) — dos quais só o `finance_storage_service.dart`
  chegou a ser incluído neste zip.

---

## 3. Arquivos ausentes que precisam ser restaurados

Para o projeto voltar a compilar e refletir o que a documentação descreve,
faltam pelo menos:

```
nexus/
├── pubspec.yaml                                ❌ CRÍTICO — sem isso, nada builda
└── lib/
    ├── main.dart                               ❌ entry point + NexusShell (bottom nav)
    ├── models/
    │   └── finance_models.dart                 ❌ modelos usados por finance_storage_service.dart
    ├── services/
    │   └── storage_service.dart                ❌ wrapper principal (XP, nível, streak, shield)
    └── screens/
        ├── ops_center_screen.dart              ❌ dashboard principal (aba 1)
        ├── focus_screen.dart                   ❌ timer de sessão + cálculo de XP
        ├── missions_screen.dart                ❌ missões semanais (aba 2)
        ├── profile_screen.dart                 ❌ perfil, conquistas, histórico (aba 3)
        ├── mission_complete_overlay.dart        ❌ overlay de confete
        ├── finance_screen.dart                 ❌ dashboard financeiro
        ├── finance_transaction_sheet.dart      ❌ registro de transação
        └── finance_goal_sheet.dart             ❌ criação/aporte em meta de poupança
```

Também recomendado:
- Preencher `lib/services/notification_service.dart` (hoje vazio) ou removê-lo
  se ainda não tem uso — do contrário é um arquivo morto no repositório.
- Adicionar `ios/` e `macos/` se o app também terá build para essas
  plataformas (hoje `.metadata` referencia essas plataformas, mas as pastas
  não existem no zip).

---

## 4. Dívidas técnicas já conhecidas (segundo `doc.txt`, seção 11)

Estas são preexistentes ao problema de arquivos ausentes — valem para quando
o código for restaurado/reconstruído:

| Dívida | Descrição |
|---|---|
| Duas fórmulas de XP/nível | `OpsCenterScreen` usa progressão multiplicativa (`xp * 1.5` por nível); `ProfileScreen` usa fórmula quadrática (`n² * 100`). Precisam ser unificadas. |
| Ícone de perfil redundante | Header do `OpsCenter` ainda tem ícone de perfil, hoje redundante com a nav bar. |
| Missões hardcoded | Definidas em `_buildDefinitions()` sem backend — mover para JSON/Firebase se precisar escalar. |
| Sem testes automatizados | Apenas o smoke test padrão do Flutter; falta cobertura de streak e cálculo de XP. |
| SharedPreferences sem criptografia | Dados de progresso em texto plano; considerar `flutter_secure_storage` no futuro. |

---

## 5. Recomendação de próximos passos

1. **Localizar a origem do `lib/` completo** — provavelmente existe em outro
   zip/versão anterior (o nome do arquivo `nexus-v3-web-fixed_1` sugere que
   é uma correção pontual do build web, não o pacote completo do projeto).
2. Se este zip for de fato só um *patch* de web + módulo financeiro, mesclar
   com a base de código principal antes de tentar rodar `flutter pub get` /
   `flutter run`.
3. Criar (ou restaurar) `lib/models/finance_models.dart` antes de qualquer
   tentativa de compilar o `finance_storage_service.dart`.
4. Depois de restaurado, seguir o roteiro de integração já descrito em
   `doc/INTEGRACAO_FINANCE.md` (copiar arquivos, atualizar `main.dart`,
   confirmar dependências no `pubspec.yaml`).

---

*Documento gerado automaticamente a partir da inspeção do conteúdo do zip
enviado. Não substitui uma revisão manual do repositório Git original do
projeto.*
