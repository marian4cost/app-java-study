# Java gamificado para celular

## MVP Flutter

```sh
flutter pub get
flutter test
flutter run
```

O app abre na fase Pilhas para permitir o teste da lição piloto desde o primeiro acesso. O onboarding, as tentativas, o progresso, os cafés e o cartão desbloqueado são guardados no dispositivo. `pilhas.json` é o asset de autoria lido pelo app. Filas, Listas encadeadas, Recursividade, sincronização, ranking online e execução no Playground estão previstos na especificação abaixo.

Especificação do MVP para Android e iOS. A primeira visita leva da calibração à primeira micro-lição de 3 a 5 minutos. A trilha registra uma sequência obrigatória, e o índice dá acesso direto à consulta e à revisão. As capturas de Motiro e Duolingo orientam a hierarquia das telas, o mapa e a interação por toque. A identidade usa tipografia, ícones e componentes próprios.

## 1. Fluxo e wireframes textuais

```text
Primeiro acesso → Onboarding 1 → 2 → 3 → 4 → Trilha / Introdução
Retorno → Trilha / retomar a lição em andamento ou abrir a próxima
Trilha → hexágono ativo → cartão flutuante → Começar +25 XP
       → teoria ou Praticar → exercícios → Habilidades a reforçar
       → conclusão → próxima lição
                  ↳ fase concluída → Cartão de Bolso → próxima fase
Índice → fase desbloqueada → cartão disponível ou lições da fase
Código de teoria/cartão → Testar → Playground → voltar à origem
```

Fundo `#131F24`, superfícies `#1D2B32`, bordas `#37464F`, avanço e progresso em `#00E5A8` e prática e banners em `#FF9600`. Texto escuro sobre os botões preenchidos. Código monoespaçado com realce sintático em `#0D1117` e saída em `#000000`. Use Instrument Sans para interface e IBM Plex Mono para código. Combine cor, ícone e rótulo nos estados. Dê nome acessível aos alvos e preserve o conteúdo com fonte ampliada, áreas seguras e redução de movimento.

**1. Onboarding.** Cabeçalho com Voltar a partir do passo 2 e contador “1 de 4”. Pergunta acima dos cards, com título, subtítulo e marca de seleção. Rodapé fixo com quatro pontos e Continuar, que vira Começar no passo 4. Uma escolha por pergunta. No quarto passo, as duas perguntas ficam na mesma tela em duas seções roláveis. Cada passo salva o rascunho local. Começar finaliza e posiciona o mapa em Introdução, sem formulário de conta.

| Passo | Cards e subtítulos sugeridos |
| --- | --- |
| 1. Qual é seu objetivo? | **Aprender do zero** · Comece com prática guiada. / **Praticar projetos** · Aplique Java em exemplos. / **Evoluir carreira** · Monte uma rotina de prática. |
| 2. Quanto tempo por dia? | **10 minutos/dia** · Faça sessões curtas. / **15 minutos/dia** · Combine lições e revisão. / **25 minutos/dia** · Reserve tempo para praticar. |
| 3. Como você prefere aprender? | **Explicação rápida** · Leia o conceito antes do exemplo. / **Exemplo prático** · Comece vendo código e saída. / **Quiz e desafio** · Comece pela prática guiada. |
| 4. Como você quer evoluir? | **Sozinho** · Acompanhe suas metas. / **Com comunidade** · Veja atividades sociais quando estiverem disponíveis. / **Ranking e desafios** · Compare seu XP semanal ao aderir. |
| 4. Qual seu nível hoje? | **Começando agora** · Veja dicas passo a passo. / **Já sei um pouco** · Revise os fundamentos. / **Quero desafio** · Receba questões extras quando disponíveis. |

Objetivo seleciona temas de exemplos, minutos calibram a meta diária, preferência ajusta a abertura do conteúdo e nível regula dicas. Todos começam no primeiro nó. A escolha social preenche uma preferência e a publicação no ranking exige adesão no Perfil.

**2. Trilha.** Topo fixo com Java, fogo + ofensiva, xícara + cafés e botão Guia. Logo abaixo, banner âmbar fixo “MUNDO 2 · FASE 1 / Controle de Fluxo” e botão Caderno, ambos sincronizados com a fase visível. O mapa vertical conecta hexágonos em zigue-zague, um por lição, com nome e barra de progresso. Introdução, Variáveis, Condicionais, Laços, Arrays, Pilhas e Listas são marcos dessa sequência. Nó ativo com borda menta abre um cartão ancorado com título, duração e **COMEÇAR +25 XP** ou **RETOMAR**. Nó cinza com cadeado âmbar informa o pré-requisito. Nó concluído mostra marca de conclusão e oferece **Revisar**. Ao trocar de aba, preserve a posição do mapa. Um atalho “Voltar à lição atual” reaparece ao navegar longe.

**Navegação inferior fixa nas cinco abas.** Trilha `</>` · Ranking (gráfico) · Perfil (pessoa) · Cartões (lâmpada) · Playground (controle). A aba ativa usa indicador e rótulo. Ranking mostra liga, XP semanal e ofensiva pessoal, com estatísticas locais disponíveis para visitante. Perfil mostra avatar, XP total, Honra, fases concluídas e histórico de duelos quando a função estiver habilitada. Onboarding e micro-lição usam tela cheia. Voltar da lição restaura a aba e a posição de origem.

**3. Micro-lição.** Topo com fechar, progresso azul–ciano com rótulo “2 de 5”, pílula âmbar **Praticar** na teoria e saldo de cafés. Fechar salva sessão, etapa e rascunho de resposta. Cada card traz título, um parágrafo curto com termos em âmbar/menta, bloco de código, ações **Copiar**, **Expandir** e **Testar**, depois console previsto. No exercício, a área central mostra enunciado, código ou simulador. Previsão tem três opções, Parsons monta linhas pautadas, lacunas recebem tokens por toque e caça ao bug seleciona linhas numeradas. Tocar em um bloco ou token já encaixado o devolve ao banco. **Verificar**, fixo na base, ativa com uma resposta completa. Feedback explica o resultado em texto e ícone, e o botão vira **Próximo**. Na visualização, os botões executam uma operação por toque, movem o topo ou as referências e atualizam o retorno. **Reiniciar** restaura a cena.

**4. Cartões de Bolso e Índice.** Topo com “Cartões de Bolso” e busca por tópico. Lista vertical agrupada por Mundo → Fase, com progresso e estado de acesso. Uma fase acessível leva às suas lições disponíveis. O cartão é liberado ao concluir a fase. Para fases futuras, mostre o título e o pré-requisito. O detalhe exibe regra em linguagem curta, código, saída, fonte por seção/página e ações **Praticar** e **Testar**. O caderno do banner abre diretamente o detalhe ou a condição para liberar o cartão.

**5. Playground.** Topo com “Playground Java” e volta contextual quando aberto por outro fluxo. Editor numerado com realce sintático, modelo **Programa** (`Main`) ou **Trecho** (o app gera a classe e o método de entrada), e área recolhível “Entrada (stdin)” para exemplos com `Scanner`. Barra acima do teclado insere `{ } ( ) ; [ ] " '` no cursor. **EXECUTAR ▶** inicia um job. Console mostra saída padrão, erros ou tempo limite, com linha clicável quando houver diagnóstico de compilação. Com o teclado aberto, a barra de símbolos ocupa a área inferior e a navegação volta ao fechá-lo. Rascunhos ficam no aparelho. Sem rede, o editor e os atalhos continuam disponíveis, e o console informa quando a execução remota pode ser tentada novamente.

## 2. Currículo e fontes

| Mundo | Fases em ordem e exemplos de micro-lições | Base editorial |
| --- | --- | --- |
| 1. Fundamentos e Lógica Pura | **Introdução e saída** · sequência de instruções e `System.out.println`. **Variáveis e tipos** · `int`, `double`, `boolean`, `char` e `String` como tipo de referência. **Operadores e entrada** · aritmética, comparações, lógica e `Scanner`. | Fundamentos, pp. 2–6 |
| 2. Controle de Fluxo | **Decisões** · `if/else` e `switch`. **Laços** · `while`, `do-while` e `for`, com tabela de valores por iteração. | Fundamentos, pp. 6–8 |
| 3. Modularização e Base de Objetos | **Métodos** · chamada, parâmetros e retorno. **Classes e objetos** · atributos, criação com `new` e duas variáveis apontando para o mesmo objeto. | POO, pp. 2–5, e exemplos de métodos em Fundamentos |
| 4. Estruturas Lineares Estáticas | **Vetores e matrizes** · índice, limites, linhas e colunas. **Busca** · linear e binária, com vetor ordenado para a busca binária. **Ordenação** · seleção e acompanhamento de trocas. | Estruturas, pp. 3–4, com complementos editoriais para matrizes e ordenação por seleção |
| 5. Estrutura de Dados 1 | **Pilhas** · LIFO, `push/pop/peek`. **Filas** · FIFO, `enqueue/dequeue` mapeados para `offer/poll`. **Listas encadeadas** · nó, referências `head` e `next`, `inserirInicio`. **Recursividade** · caso-base, chamadas e retornos na pilha. | Estruturas, pp. 4–9 e 16–17, com exercício introdutório de recursão derivado e revisado separadamente |

Nos Mundos 1–4, trechos guiados mostram variáveis, índices e referências em quadros passo a passo. O exercício interativo de memória fica no Mundo 5. O currículo alterna previsão, Parsons, lacunas e caça ao bug conforme o objetivo e os erros anteriores. O simulador entra nas lições de ED1 sobre operações em estruturas. A primeira sessão usa a ordem editorial. Revisões podem alternar variantes da mesma habilidade com base nos itens vencidos. Uma tentativa fixa a revisão do conteúdo, os itens e a ordem para permitir retomada.

Cada Cartão de Bolso é escrito a partir da seção pertinente, com síntese, exemplo e saída conferidos em Java. Registre o caminho do PDF, o commit, a seção e as páginas. Marque complementos editoriais onde a fonte só oferece contexto. As capturas são referência visual, e seus exemplos de JavaScript ficam fora do currículo Java.

- [Fundamentos de Programação em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Fundamentos_Programa%C3%A7%C3%A3o_Java.pdf)
- [Programação Orientada a Objetos em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Prog_Orientada_Objetos_Java.pdf)
- [Estruturas de Dados em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Estruturas_de_Dados_Java.pdf)

## 3. Modelo relacional e contrato JSON

IDs de catálogo são estáveis, posições começam em 1 e a revisão publicada é imutável. IDs de usuário, sessão e eventos são UUID. Campos de data/hora são `timestamptz`, dias civis são `date`, deltas e contadores são inteiros. Postgres guarda relações e chaves. `jsonb` guarda blocos de teoria, configurações com formato variável e respostas tipadas. As tabelas abaixo descrevem o modelo de implementação.

| Entidade | Campos e restrições |
| --- | --- |
| `world` | `id PK, position UNIQUE, title` |
| `phase` | `id PK, world_id FK, position, title`. Único por mundo e posição. |
| `lesson` | `id PK, phase_id FK, position, title`. Único por fase e posição. A lição anterior na ordem mundo/fase/lição é o pré-requisito. |
| `lesson_revision` | `(lesson_id, revision) PK, duration_seconds, objective, xp, setup JSONB, theory_cards JSONB, published_at`. |
| `exercise` | `(lesson_id, revision, exercise_id) PK, position, type, skill_id, client_payload JSONB`. FK para a revisão e posição única nela. |
| `exercise_solution` | Mesma PK/FK do exercício, `answer JSONB, correct_feedback`. Acesso de servidor para ranking e desafios. |
| `source_reference` | `id PK, repository_url, commit_sha, pdf_path, section, page_from, page_to`. Lições e cartões referenciam uma fonte. |
| `pocket_card` | `(id, revision) PK, unlock_phase_id FK, source_id FK, title, body JSONB, published_at`. Disponibilidade derivada da conclusão da fase. |
| `learner` | `id PK, auth_user_id UNIQUE, timezone, display_name, avatar_key, onboarding JSONB, ranked_opt_in_at`. Perfil local pode existir antes da identidade remota. |
| `lesson_progress` | `(learner_id, lesson_id) PK, first_completed_at, best_correct_count, completed_revision`. Estados disponível, ativo e bloqueado são derivados a partir da trilha e das sessões. |
| `lesson_session` | `id PK, learner_id FK, lesson_id, revision, mode, state, items JSONB, cursor, state_version, completed_at`. FK para revisão e no máximo uma sessão ativa por aluno e modo. |
| `exercise_attempt` | `event_id PK, session_id FK, exercise_id, response JSONB, correct, created_at`. FK composta para exercício da revisão da sessão. |
| `review_item` | `(learner_id, lesson_id, exercise_id) PK, revision, skill_id, due_at, interval_step, last_attempt_id`. Remapear revisões pelo ID estável ou aposentar questão removida. |
| `activity_day` | `(learner_id, local_date) PK, timezone_used, first_event_id`. Materializa os dias que contam para ofensiva. |
| `game_event` | `id PK, learner_id FK, kind, dedupe_key, xp_delta, coffee_delta, honor_delta, occurred_at`. Único por aluno, tipo e chave semântica. |
| `game_balance` | `learner_id PK/FK, xp_total, coffees, honor, next_coffee_at`. Projeção transacional do livro de eventos. |
| `league_membership` | `(week_start, learner_id) PK, league, cohort`. Ranking consulta apenas XP elegível na semana. |
| `duel / duel_player` | `duel(id PK, state, started_at, finalized_at)`, `duel_player(duel_id, learner_id, score, result)` com PK composta e dois participantes ao finalizar. |

[Schema da micro-lição](licao.schema.json) e [lição de Pilhas](pilhas.json). O pacote de autoria inclui dados de renderização e gabarito, com o cartão opcional para importar a recompensa da fase. O importador projeta `client_payload` e `exercise_solution`. Em prática offline, um pacote local com gabarito permite feedback provisório. Em desafios ranqueados, use itens reservados e feedback do servidor. Cada formato envia um ID de escolha, sequência de IDs, mapa lacuna → token, ID de linha ou sequência de operações. O servidor refaz a simulação com as ações autorizadas e calcula os retornos e o estado final. Para lista encadeada, o renderizador atribui identidade estável aos nós e calcula `head` e `next` após cada operação. A publicação também valida referências internas, unicidade de IDs, lacunas, pré-requisitos e compatibilidade entre estrutura, orientação e operações.

### Progressão, gamificação e revisão

- **Desbloqueio.** Corrigir todos os itens obrigatórios da tentativa conclui a lição. Erros voltam na rodada “Habilidades a reforçar” ao final. A primeira conclusão de cada lição vale 25 XP. Completar todas as lições da fase libera o cartão e o primeiro nó da fase seguinte.
- **Cafés.** Proposta inicial de 5 cafés no máximo. O primeiro erro de cada questão na rodada guiada consome um café, quando houver saldo. Reponha um a cada 30 minutos até o limite. Com saldo zero, o aluno segue com dicas e prática guiada, mantendo acesso à trilha e à revisão. Erros na rodada de reforço ficam livres de cobrança.
- **Revisão espaçada.** Errou, entra no reforço da lição e fica disponível para revisão no dia seguinte, mesmo que seja corrigida na mesma sessão. Acertos em sessões futuras avançam a agenda para 3, 7 e 14 dias após a revisão anterior. Novo erro retorna ao intervalo de um dia. O desafio diário prioriza itens vencidos e a habilidade com mais erros recentes.
- **Ofensiva, XP semanal e Honra.** Concluir uma lição ou desafio diário registra um dia de estudo no fuso IANA do aluno. Dois dias consecutivos prolongam a sequência, um dia civil sem atividade qualificada interrompe a contagem. Atividade sincronizada conta no dia de aceitação pelo servidor. A semana competitiva começa segunda-feira, 00h UTC. Só sessões competitivas validadas online alimentam a liga. Honra inicia em 1.500 na proposta de produto e varia pelo resultado entre participantes nos duelos futuros. A primeira versão exibe estatísticas pessoais e pode liberar ligas antes de comunidade e duelos.
- **Sincronização.** Grave rascunho e fila de eventos em SQLite junto com o avanço local. Envie em ordem por sessão com ID de evento e revisão. O servidor valida a transição e aplica progresso, XP, energia e revisão na mesma transação. A chave semântica da recompensa é a lição para primeira conclusão, o exercício mais a sessão para a primeira cobrança, e o duelo mais o participante para Honra. Bloqueie a projeção do saldo na transação. Reenvios retornam o resultado anterior e sessões concorrentes reconciliam pelo estado persistido e pela versão. A interface distingue sincronizado de pendente.

## 4. Lição piloto · Pilhas e o topo

**Meta.** Em cerca de 4 minutos, o aluno prevê e controla o topo com `push`, `peek` e `pop`. O pacote traz três cards de uma frase curta cada, cinco exercícios e o cartão da fase. Dimensione os cards para até três linhas na largura padrão e permita expansão quando a fonte do sistema for ampliada. As variáveis de cada exemplo são reiniciadas. Ao abrir “Testar”, envolva o corpo comum e o trecho em `Main.main` e acrescente os imports do pacote.

| Exercício | Resposta e evidência esperada |
| --- | --- |
| Previsão de saída | Empilhar 3 e 8, remover e consultar imprime 8 e depois 3. |
| Parsons | Empilhar 2 → empilhar 7 → remover → imprimir o topo. Saída 2. |
| Lacunas | Usar `peek` para consultar e `pop` para remover. Saída 5. |
| Caça ao bug | A segunda chamada a `pop()` dispara `NoSuchElementException`. A chamada a `peek()` entre as remoções imprime `null`. |
| Simulador | Estado inicial `[10]` da base ao topo. `push(20)` → `push(30)` → `peek()` retorna 30 → `pop()` retorna 30. Estado final `[10, 20]`. |

O simulador anima a pilha como blocos com indicador **topo**, atualiza o valor retornado e anuncia o estado também em texto. Armazena o histórico de ações, com desfazer e reiniciar. Se a pilha estiver vazia, `peek()` produz `null` e `pop()` mostra a exceção sem alterar a estrutura. Para pontuar, exige ordem, retornos e estado final do desafio. O cartão final resume LIFO e as operações. A seção 7.3 do DevNotes fornece o modelo didático. A documentação de Java define o comportamento vazio e o uso de `Deque` como pilha. [Java 21 · Deque](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/Deque.html)

## 5. Stack e execução Java

- **Mobile.** Flutter e Dart para Android e iOS, com tema próprio, editor monoespaçado e simulador dirigido por estados. Use SQLite para preferências, conteúdo, tentativas locais e fila de sincronização. Interponha repositórios entre as telas e as fontes local/remota. Empacote a primeira versão do catálogo no aplicativo e atualize por revisões. [Flutter offline-first](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- **Backend.** Supabase com Postgres, Auth anônimo ao sincronizar pela primeira vez e vínculo opcional com conta no Perfil para recuperação. Políticas por usuário protegem progresso e rascunhos sincronizados. Uma função de servidor valida tentativas e chama a transação de recompensas. A conta pode entrar após o onboarding. [Supabase · autenticação anônima](https://supabase.com/docs/guides/auth/auth-anonymous)
- **Exercícios.** Validação imediata por IDs e estados determinísticos em Dart. Na publicação, compile os trechos Java e confira as saídas previstas no JDK escolhido. Uma submissão competitiva revalida com o gabarito do servidor. O simulador trabalha com dados e comandos descritos no pacote, sem custo de iniciar uma JVM por questão.
- **Playground.** JDK 21 no servidor. Uma API recebe modo, código e `stdin`, devolve um ID de execução e publica estado, saída e diagnóstico. Worker separado compila e executa em ambiente descartável isolado, por exemplo um contêiner sob gVisor, sem rede externa e sem credenciais no ambiente. Limite tempo, CPU, memória, processos, tamanho de entrada, saída e concorrência. O modo Trecho é encapsulado no servidor, que ajusta os números de linha dos diagnósticos ao editor. Inclua cancelamento, timeout e cota por identidade. O cliente conserva o rascunho quando o serviço está indisponível. [Documentação do gVisor](https://gvisor.dev/docs/)
