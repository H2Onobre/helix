# CHANGELOG — Melhorias nos Cards de Tempo

> Aplicado sobre `helix-v7.zip`. Gera `helix-v8.zip`.
> Baseado no changelog "Melhorias nos Cards de Tempo" enviado pelo usuário.

## 1. O que existia antes

Na `FocusScreen`, a seleção de duração era feita por:

- 4 chips fixos e hardcoded: 25/45/60/90 min (`_kDurations`).
- 1 chip "Personalizado" que abria um seletor de horas/minutos
  (`_CustomDurationDialog`) sem campo de nome.
- Uma segunda fileira (`_recentCustomDurationsRow`), exibida só quando
  havia pelo menos um tempo avulso, mostrando até 5 tempos personalizados
  recentes (`FocusSessionService.recentCustomDurations`) — sem nome,
  identificados apenas pelo número de minutos.

Não havia conceito de "card" nomeado, nem tela de histórico, nem regra de
expurgo.

## 2. O que foi implementado

### 2.1 Modelo `TimeCard` (`lib/models/time_card.dart`)

Cada card agora guarda:

- `id`, `name`, `minutes`
- `createdAt` — data de criação
- `lastUsedAt` — data da última utilização (`null` se nunca usado)
- `useCount` — quantidade de utilizações

Serializado em JSON para persistência.

### 2.2 `TimeCardsService` (`lib/services/time_cards_service.dart`)

Novo serviço singleton (`ChangeNotifier`), responsável por toda a lógica:

- **`recentCards`** — os 5 cards mais recentemente utilizados
  (`lastUsedAt` desc); cards nunca usados são desempatados pela ordem de
  criação, o que mantém os 5 padrões visíveis até o usuário começar a usar
  tempos de fato.
- **`recordUsage(cardId)`** — chamado ao **iniciar uma sessão** (não ao
  apenas tocar/selecionar o card), move o card para a 1ª posição e
  incrementa `useCount`. Implementa a regra "essa atualização deverá
  ocorrer imediatamente após iniciar uma sessão utilizando o card".
- **`createCustomCard({name, minutes})`** — cria um novo card já com
  `lastUsedAt` marcado, para que ele "seja incluído automaticamente entre
  os cards recentes da barra superior" assim que criado.
- **Persistência permanente** — todos os cards (inclusive os fora da
  barra) ficam salvos em `SharedPreferences` (`time_cards_v1`), mesmo após
  fechar/atualizar o app.
- **Expurgo de 30 dias** — na restauração (`restore()`), cards que **não**
  estão entre os 5 recentes e cujo último uso (ou criação, se nunca
  usados) passou de 30 dias são removidos permanentemente. Cards que
  seguem na barra principal nunca são expurgados por essa regra.
- **Seed inicial** — na primeira execução, semeia 5 cards padrão: 15, 25,
  45, 60 e 90 minutos (mesmos valores do "Cenário de Funcionamento" do
  changelog original).

### 2.3 Barra superior (6 cards fixos)

Em `FocusScreen._timeCardsBar()`:

- Posições 1–5: `TimeCardsService.recentCards`, reordenados
  automaticamente a cada início de sessão.
- Posição 6: card fixo **"Histórico"**, que nunca entra na regra de
  ordenação e sempre abre `TimeCardsHistoryScreen`.
- Rolagem horizontal mantida (`ListView` horizontal), como antes.

### 2.4 Criação de card personalizado

Botão **"+ Personalizado"**, sempre visível abaixo da barra (não ocupa uma
das 6 posições fixas), abre `_CreateCustomCardDialog`:

- Campo **Nome** (obrigatório, até 30 caracteres).
- Campo **Tempo** (reaproveita o seletor de horas/minutos já existente no
  app, validado entre 5 min e 12h).
- Botão **Salvar** desabilitado até nome e tempo válidos.
- Ao salvar: cria o card via `TimeCardsService.createCustomCard()`, já o
  seleciona como duração pendente — o usuário pode iniciar a sessão
  imediatamente.

### 2.5 Tela de Histórico (`lib/screens/time_cards_history_screen.dart`)

Lista **todos** os cards cadastrados (recentes ou não), mostrando por
card: nome, tempo, quantidade de usos e data do último uso (ou "nunca
utilizado"). Cards atualmente na barra principal recebem uma etiqueta "na
barra".

- Tocar em um card devolve-o para a `FocusScreen` como seleção — ele só
  volta de fato para a barra principal quando uma sessão é efetivamente
  iniciada com ele (mesma regra da barra: reordenação ocorre no início da
  sessão, não na seleção).
- Toque longo permite exclusão manual (funcionalidade adicional, não
  pedida explicitamente, mas útil para o usuário limpar cards de teste sem
  esperar os 30 dias do expurgo automático).

### 2.6 Integração com `FocusScreen`

- `_pendingCardId` — novo estado local que rastreia qual card está
  selecionado para a próxima sessão.
- `_start()` — agora chama `TimeCardsService.recordUsage(_pendingCardId)`
  antes de configurar/iniciar a sessão no `FocusSessionService`, garantindo
  que o registro de uso (e a reordenação) aconteça exatamente no momento
  de iniciar a sessão, e não ao apenas tocar no card.
- `initState()` — escolhe um card inicial compatível com a duração padrão
  do `FocusSessionService`, e passa a escutar `TimeCardsService` (além do
  `FocusSessionService` já escutado) para reconstruir a UI sempre que os
  cards mudarem (uso, criação ou exclusão).

## 3. Limpeza de código morto

`lib/services/focus_session_service.dart` teve removido o mecanismo antigo
e agora redundante:

- Campo `recentCustomDurations`
- Chave `_keyCustomDurations`
- Método `registerCustomDuration()`

Toda essa responsabilidade passa a viver exclusivamente em
`TimeCardsService`.

## 4. Arquivos novos/alterados nesta rodada

| Arquivo | Alteração |
|---|---|
| `lib/models/time_card.dart` | **Novo** — modelo `TimeCard` |
| `lib/services/time_cards_service.dart` | **Novo** — serviço de gestão dos cards |
| `lib/screens/time_cards_history_screen.dart` | **Novo** — tela de Histórico |
| `lib/screens/focus_screen.dart` | Barra de duração fixa substituída pela barra de 6 Cards de Tempo; novo diálogo de criação com nome |
| `lib/services/focus_session_service.dart` | Removido mecanismo antigo de tempos personalizados avulsos |
| `lib/main.dart` | `TimeCardsService.instance.restore()` adicionado ao startup |

## 5. O que não foi implementado (fora do escopo do changelog original)

- Edição do nome/tempo de um card já existente (o changelog só pede
  criação; cards mal nomeados hoje precisam ser excluídos e recriados).
- Reordenação manual (drag-and-drop) dos cards — a ordenação é
  inteiramente automática por uso, como especificado.
