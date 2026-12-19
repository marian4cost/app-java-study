# Java em Prática

App Flutter de estudo individual, de Lógica de Programação até Estruturas de Dados 1. As lições, os exercícios e os Cartões de Bolso ficam no aparelho. Os artigos e vídeos complementares abrem no navegador e exigem conexão.

## Executar e validar

```sh
flutter pub get
scripts/run_qa.sh
flutter run
```

O validador do catálogo usa Python 3 com `jsonschema` e os comandos `java` e `javac` do JDK 21. No Linux, os testes usam a biblioteca SQLite do sistema. Instale o pacote de desenvolvimento do SQLite se faltar o arquivo `libsqlite3.so`. O script também aceita `FLUTTER_BIN`, `PYTHON_BIN` e `JAVA_HOME`. O aplicativo usa o SQLite nativo de Android/iOS via `sqflite`.

## Fluxo e telas

1. **Onboarding** · Objetivo → tempo por dia → preferência de estudo → nível atual. Cada etapa registra a escolha e a segunda define a meta inicial.
2. **Trilha** · Cinco mundos e fases em zigue-zague. O banner mostra o mundo selecionado e o avanço. Tocar em uma fase abre o objetivo, o pré-requisito ou a ação de começar, retomar ou revisar. Concluir uma fase libera a próxima da sequência.
3. **Micro-lição** · Cada fase alterna explicação e prática em três miniatividades. A teoria seguinte aparece depois dos exercícios da etapa atual. O app retoma na etapa salva. O atalho **Praticar** abre os exercícios diretamente.
4. **Cartões** · Índice agrupado por mundo, com filtro de fases desbloqueadas. A conclusão libera o resumo offline, o exemplo Java copiável e seus links complementares. **Testar no Playground** carrega o programa e a entrada do exemplo.
5. **Playground** · Editor com linhas numeradas, modelo inicial e atalhos de sintaxe. O console exibe a saída, os erros e o tempo do programa.
6. **Perfil** · Ofensiva diária, fases concluídas, meta de estudo e conquistas por lição, Mundo, prova e miniprojeto. Builds de depuração oferecem um reset de teste com confirmação.

A navegação inferior tem quatro destinos, na ordem **Trilha**, **Cartões**, **Playground** e **Perfil**. A identidade usa `#131F24` no fundo, `#1D2B32` nos cards, menta `#00E5A8` para ação e âmbar `#FF9600` para destaque. Código aparece em `#0D1117` e saída em `#000000`.

## Curso

| Mundo | Fases |
| --- | --- |
| 1 · Fundamentos e Lógica Pura | Anatomia do Java, saída e comentários · Variáveis, primitivos e String · Operadores e Scanner |
| 2 · Controle de Fluxo | Condicionais, ternário e switch · while e do-while · for, break, continue e laços aninhados |
| 3 · Modularização e POO | Métodos e sobrecarga · Classes, construtores e this · Encapsulamento, referências, null e polimorfismo |
| 4 · Estruturas Lineares Estáticas | Vetores e limites · Matrizes · Busca linear, busca binária e ordenação por seleção |
| 5 · Estruturas de Dados 1 | Pilhas LIFO · Filas FIFO e fila circular · Listas encadeadas com head, prox e atual · Recursividade e retornos do fatorial |

Cada fase tem uma micro-lição, cinco exercícios e um Cartão de Bolso. Previsão de saída, Parsons, lacunas e caça ao bug são usados em todos os mundos. As fases 1.2 a 2.3, 3.1, 3.2 e 4.2 simulam o estado de variáveis em etapas. A fase 3.3 usa uma visualização de referências a objetos e a `null`. As fases 4.1 e 4.3 usam vetores indexados para acompanhar acessos, comparações e trocas.

No Mundo 5, a primeira conclusão de Pilhas libera Filas. O simulador da fila distingue a ordem de atendimento dos slots físicos do vetor. O da lista mostra ligações `prox`, permite atualizar `head` e percorrer com `atual`. Na recursão, cada quadro de `fatorial(n)` aguarda o resultado da chamada seguinte até chegar ao caso base.

As lições ficam em [curriculum](curriculum/). A [lição piloto de Pilhas](pilhas.json) mantém seu identificador para recuperar o progresso de instalações anteriores. O [schema](licao.schema.json) valida os pacotes. O campo `pocketCard.recursos_extras` aceita um artigo e um vídeo.

### Fontes

A curadoria parte dos PDFs DevNotes e dos capítulos da Caelum FJ-11 e do Dev.java usados em POO. Cada lição registra a fonte, a seção e as páginas de materiais paginados. Os exemplos, questões e sequências visuais são material original adaptado ao formato de micro-lição. Matrizes, ordenação por seleção e a visualização da recursão recebem complementos didáticos onde os PDFs citados oferecem contexto parcial.

- [Fundamentos de Programação em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Fundamentos_Programa%C3%A7%C3%A3o_Java.pdf)
- [Programação Orientada a Objetos em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Prog_Orientada_Objetos_Java.pdf)
- [Estruturas de Dados em Java](https://github.com/marian4cost/DevNotes/blob/aee6ecdca5dccc2281006e56eca7acf513737697/Estruturas_de_Dados_Java.pdf)
- [Dev.java](https://dev.java/learn/), [W3Schools](https://www.w3schools.com/java/), [GeeksforGeeks](https://www.geeksforgeeks.org/java/java/)
- [Curso em Vídeo · Java Básico](https://www.cursoemvideo.com/curso/java-basico/), [Loiane Groner · Estrutura de Dados](https://loiane.training/curso/estrutura-de-dados), [Caelum · Apostila aberta FJ-11](https://github.com/caelum/apostila-java-orientacao-objetos)

## Miniprojetos

Ao terminar as lições de um Mundo, a trilha libera um miniprojeto com enunciado, código inicial editável e casos de teste. O código é salvo separadamente para cada projeto. É possível editar offline e executar quando houver conexão. O executor recebe o código e as entradas dos testes via HTTPS.

O feedback mostra a entrada usada, a saída esperada e a saída produzida. Em caso de falha, surge uma pista para o cenário ou o diagnóstico do compilador. A validação usa o comportamento observado nos casos de teste. Aprovar todos os casos registra um troféu no Perfil. As provas de proficiência continuam disponíveis na trilha.

| Mundo | Projeto | O que será testado |
| --- | --- | --- |
| Fundamentos | Calculadora de viagem | Divisão decimal, precisão e arredondamento |
| Controle de fluxo | Contagem de temperaturas | Laço, faixas e limites inclusivos |
| Orientação a objetos | Ficha de personagem | Leitura de dados, construção do objeto e saída do método |
| Vetores | Resumo do vetor | Tamanho variável, mínimo, máximo e média |
| Estruturas de dados | Pilha de caixas | Ordem LIFO, quantidade variável e pilha vazia |

Os blocos seguem a ideia de alternar ensino, prática e retomada em etapas curtas. [Como funciona a trilha de aprendizagem do Duolingo](https://blog.duolingo.com/new-duolingo-home-screen-design/?lang=en)

## SQLite, vidas e progresso

- **Catálogo** · `worlds`, `phases` e `lessons` são semeadas em transação a partir dos JSONs do aplicativo, na ordem das fases. Cada lição tem identificador estável e payload versionado.
- **Tentativa** · `user_progress` guarda conclusão, XP concedido, rascunho de tentativa e saldo de vidas de 0 a 5. Uma nova tentativa começa com cinco vidas. Cada marcação incorreta perde uma vida e entra ou permanece na fila de reforço. A tentativa conclui ao corrigir todos os exercícios. Com saldo zero, a teoria pode ser consultada e **Reiniciar lição** abre uma tentativa com cinco vidas.
- **Perfil** · `user_state` guarda XP total, último dia de estudo, ofensiva, meta e rascunho do Playground. O XP é concedido uma vez por lição e a ofensiva conta dias civis com conclusão ou revisão.
- **Compatibilidade** · A migração preserva XP, ofensiva, conclusões e meta. Uma tentativa em andamento usa a revisão em que começou, inclusive após a atualização do catálogo. O reset de teste limpa XP, ofensiva, conclusões e tentativas e mantém a meta, o onboarding e o código do Playground.

## Playground e revisão diária

O editor e os rascunhos funcionam offline. **Executar** envia o código e a entrada padrão via HTTPS ao compilador, com limite de 10 segundos para a solicitação completa. O serviço padrão é o [Judge0 CE](https://ce.judge0.com/), com Java 17 (ID 91). A validação local do currículo usa JDK 21. Para usar outra instância Judge0, configure `JAVA_PLAYGROUND_ENDPOINT`, `JAVA_PLAYGROUND_LANGUAGE_ID` e `JAVA_PLAYGROUND_VERSION` via `--dart-define`. Escolha o identificador e a versão reportados pelo executor.

Na Trilha, a revisão diária reúne até cinco exercícios e prioriza os erros que já chegaram à data de revisão. Depois de um erro, a questão volta após um dia. Acertos na revisão ampliam o intervalo para 3, 7 e até 14 dias. Na falta de questões vencidas, o app usa exercícios de fases já concluídas. A revisão concluída concede 15 XP uma vez por dia e repõe as vidas da tentativa em andamento.

## Migrar o progresso no Android

1. Na instalação atual, abra **Perfil → Backup e Migração de Progresso → Exportar Progresso**. Salve `java_em_pratica_backup_v1.json` fora da pasta privada do app. Confirme que o arquivo está acessível antes de substituir a instalação.
2. Instale a nova versão. Se a assinatura for diferente, o Android exigirá remover a instalação anterior. Faça essa troca depois de testar a restauração com uma instalação separada.
3. Conclua o onboarding na instalação nova e abra **Perfil → Importar Progresso**. Confira XP, ofensiva salva e fases concluídas na prévia antes de confirmar.

A importação substitui o progresso local em uma única transação. Ela conserva as datas gravadas no SQLite, a meta, as tentativas e o histórico de revisão. As preferências do onboarding ficam fora do backup. O JSON pode conter código digitado no Playground. O SHA-256 verifica a integridade do arquivo. Guarde o backup em um local privado.

## APK Android

```sh
flutter build apk --release
```

O APK fica em `build/app/outputs/flutter-apk/app-release.apk`. Sem credenciais de produção, o build usa a chave de depuração para teste local. Para publicar, configure `android/key.properties` com `storeFile`, `storePassword`, `keyAlias` e `keyPassword`, ou forneça as variáveis `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD`. Na CI, use a propriedade Gradle `allowDebugReleaseSigning=false` para exigir a chave de produção.
