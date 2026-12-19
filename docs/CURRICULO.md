# Inventário integral do currículo Java gamificado

O inventário cobre 16 pacotes originais (15 em `curriculum/` e a lição legada `pilhas.json`) e 10 pacotes novos (dois por mundo), totalizando 26 lições. As lições originais mantêm seus IDs e enunciados e ganharam revisão guiada. A atualização preserva o progresso. As dez lições novas usam arquivos incrementais e IDs/`phaseId` únicos.

## Lições originais

| Fase | Lição | Assuntos principais |
|---|---|---|
| 1.1 | Primeiro programa Java | Main, Class, //. Identificar a classe e o método main e imprimir uma mensagem. |
| 1.2 | Variáveis guardam valores | Primitivos numéricos, Lógicos, Texto e caractere. Declarar tipos primitivos e String e prever atribuições e conversões simples. |
| 1.3 | Operar e ler dados | Aritméticos, Comparar e combinar, Ler entrada. Aplicar operadores relacionais e lógicos e ler um número com Scanner. |
| 2.1 | Decidir com Java | if e else, Cadeia de condições, Ternário e switch. Selecionar o ramo correto usando if, else-if e switch. |
| 2.2 | Repetir com while | While, Atualizar o contador, Do-while. Rastrear a variável de controle em while e do-while. |
| 2.3 | Contar com for | For, Break e continue, Laços aninhados. Percorrer intervalos com for e reconhecer break e continue. |
| 3.1 | Criar métodos úteis | Método static, Parâmetro e retorno, Void e sobrecarga. Chamar métodos estáticos com parâmetros, sobrecarga e retorno. |
| 3.2 | Criar objetos | Classe e objeto, Atributo e construtor, this. Construir uma classe, inicializar atributos e usar this. |
| 3.3 | Referências e encapsulamento | Referência e objeto, Alias, Null. Distinguir referência e objeto e aplicar encapsulamento e herança básica. |
| 4.1 | Percorrer vetores | Índice começa em zero, Percorrer vetor, Limite do vetor. Ler e percorrer posições de um array e respeitar seu índice final. |
| 4.2 | Ler uma matriz | Linha e coluna, Percurso, Somar células. Acessar linhas e colunas de um array bidimensional. |
| 4.3 | Buscar e ordenar | Busca linear, Selection sort, Busca binária. Comparar busca linear e binária e acompanhar Selection Sort. |
| 5.1 | Pilhas e o topo | O último sai primeiro, Consultar o topo, Pilha vazia. Prever e controlar o topo de uma pilha com push, peek e pop. |
| 5.2 | Atender em ordem | Fila FIFO, Fila circular, Reutilizar posições. Aplicar FIFO com offer, poll e peek e acompanhar a fila. |
| 5.3 | Conectar nós | Nó e prox, Head e inserção, Percorrer e remover. Construir uma lista ligada e atualizar head e next ao inserir e remover. |
| 5.4 | Rastrear chamadas recursivas | Caso base, Passo recursivo, Pilha de chamadas. Identificar caso base, passo recursivo e retorno ao longo da pilha de chamadas. |

## Expansão por mundo

### Mundo 1 · Fundamentos

| Arquivo | Fase | Lição e objetivo | Subtemas e desafio contextualizado |
|---|---|---|---|
| `1-4.json` | `formatacao-saida` | **Formatar o recibo da biblioteca:** Montar uma saída legível com concatenação, escape e printf. | Concatenação, Escape e quebra de linha, printf e formatação. Biblioteca: imprima título, exemplar e multa calculada para o recibo de devolução. |
| `1-5.json` | `conversoes-constantes` | **Converter com segurança:** Aplicar conversões numéricas, constantes e precedência em um cálculo de orçamento. | Constantes final, Divisão inteira e real, Casting e precedência. Feira escolar: calcule o custo de materiais, preservando centavos e evitando divisão inteira. |

### Mundo 2 · Controle de fluxo

| Arquivo | Fase | Lição e objetivo | Subtemas e desafio contextualizado |
|---|---|---|---|
| `2-4.json` | `validacao-entrada` | **Validar dados antes de decidir:** Combinar if, validação de faixa e decisão de categoria numa inscrição. | Faixas com if/else, Validação primeiro, Condições compostas. Inscrição esportiva: aceite idade válida e classifique a categoria sem acessar dados inválidos. |
| `2-5.json` | `lacos-acumuladores` | **Acumular totais com laços:** Usar acumuladores, sentinela e controle de repetição em relatório de vendas. | Acumulador e contador, Sentinela, Laços aninhados. Cantina: some vendas válidas até a sentinela -1 e conte quantas foram registradas. |

### Mundo 3 · Orientação a objetos

| Arquivo | Fase | Lição e objetivo | Subtemas e desafio contextualizado |
|---|---|---|---|
| `3-4.json` | `encapsulamento-validacao` | **Proteger o estado de uma conta:** Criar acesso controlado a saldo e impedir alterações inválidas. | private e getters, Validação no método, Invariantes de objeto. Conta da associação: permita depósito positivo e mantenha o saldo privado. |
| `3-5.json` | `polimorfismo-composicao` | **Compor objetos por comportamento:** Aplicar interface e composição para calcular custos de uma excursão. | Interface, Implementação, Composição e polimorfismo. Excursão: some valores de atividades por uma interface comum sem acoplar o relatório às classes concretas. |

### Mundo 4 · Arrays e algoritmos

| Arquivo | Fase | Lição e objetivo | Subtemas e desafio contextualizado |
|---|---|---|---|
| `4-4.json` | `busca-em-vetor` | **Localizar dados sem perder o índice:** Implementar busca linear e devolver posição ou marcador de ausência. | Busca linear, Índice encontrado, Caso ausente. Acervo escolar: localize o código de um livro e informe seu índice; retorne -1 quando não houver. |
| `4-5.json` | `estatisticas-vetores` | **Resumir dados de um vetor:** Calcular mínimo, máximo e média com uma única travessia. | Inicialização do mínimo, Atualização de extremos, Média e conversão. Clima da semana: obtenha menor, maior e média das temperaturas registradas. |

### Mundo 5 · Estruturas de dados

| Arquivo | Fase | Lição e objetivo | Subtemas e desafio contextualizado |
|---|---|---|---|
| `5-5.json` | `pilhas-desfazer` | **Controlar desfazer com pilha:** Aplicar LIFO para empilhar ações e desfazer a última primeiro. | LIFO, push e pop, peek e pilha vazia. Editor de cartazes: registre duas alterações e desfaça a mais recente, conferindo o topo. |
| `5-6.json` | `ordenacao-comparacao` | **Escolher estrutura e ordenar registros:** Comparar custo de operação e ordenar valores com Selection Sort. | Selection Sort, Troca e invariante, Pré-condição da busca binária. Arquivo de notas: ordene três notas e explique quando busca binária é válida. |

## Plano de avaliação das lições novas

Cada lição nova tem cinco questões. As quatro primeiras pedem previsão de saída, preenchimento de uma lacuna, montagem do código em ordem e localização de um erro. A quinta muda os dados ou a condição para verificar se a pessoa consegue aplicar o que aprendeu. As lições originais também incluem simuladores quando acompanhar valores, índices ou referências faz parte do objetivo.

Ao errar, a pessoa abre uma revisão com a regra e um exemplo executado. Nos simuladores de variáveis e referências, a revisão destaca a primeira etapa divergente. A aplicação usa outro caso, com três alternativas. Um acerto nessa aplicação resolve o item na prática e o erro continua disponível para revisão espaçada. Em prova, a revisão orienta uma nova tentativa da questão avaliada.

Avaliação formativa: observar previsão de estado/saída, escolha da operação, respeito aos limites e justificativa da correção indicada pelo coaching. Critério recomendado de domínio: pelo menos 4 de 5 respostas corretas e explicação de um caso limite, como entrada inválida, vetor sem alvo, pilha vazia ou divisão real. Esse critério é uma recomendação para avaliação docente. No aplicativo, a progressão segue as regras de conclusão das lições e provas.


## Sugestões não incluídas

Para uma etapa seguinte, recomendo projetos de várias aulas, exercícios com entrada interativa, uso de IDE e testes escritos pelo estudante. Persistência, banco de dados, interfaces gráficas, concorrência, streams, generics em profundidade, árvores, grafos e complexidade formal são propostas para módulos posteriores. Os recursos externos são materiais de consulta.


## Recomendações por mundo

| Mundo | Subtemas cobertos atualmente | Próximos passos recomendados |
|---|---|---|
| 1 · Fundamentos | Anatomia do programa, variáveis e tipos, operadores e entrada, formatação, constantes e conversões. | Exercícios graduais que combinem leitura/validação de entrada, formatação e conversão num único programa curto; prática espaçada de tipos e precedência. |
| 2 · Controle de fluxo | Condicionais, faixas, `switch`, `while`, `do-while`, `for`, `break`/`continue`, sentinelas e acumuladores. | Casos de teste de fronteira e depuração de laços; combinar validação, contagem e acumulação num relatório contextualizado. |
| 3 · Orientação a objetos | Métodos, parâmetros/retornos, classes, construtores, `this`, referências, alias, `null`, encapsulamento, herança, interfaces e composição. | Ampliar projetos pequenos com responsabilidades separadas, contratos de interface e testes de invariantes, incluindo casos nulos e entradas inválidas. |
| 4 · Arrays e algoritmos | Vetores, matrizes, índices e limites, busca linear/binária, Selection Sort, mínimo, máximo e média. | Introduzir comparação de custos de operações e casos de teste para vetores vazios/duplicados; expandir busca/ordenação sem exigir análise formal nesta etapa. |
| 5 · Estruturas de dados | Pilhas LIFO, filas FIFO/circular, listas encadeadas, referências de nós, recursão e ordenação/busca aplicada. | Construir implementações reutilizáveis com operações de borda, comparar estruturas para cenários de uso e depois apresentar árvores/grafos e complexidade como módulos futuros. |

## Referência pedagógica

A sequência de exemplos resolvidos curtos alternados com aplicação independente, perguntas de transferência e solicitação de explicações foi informada pelo guia do What Works Clearinghouse, em especial pelas recomendações de intercalar exemplos resolvidos e exercícios de resolução e de fazer perguntas explicativas profundas: [Organizing Instruction and Study to Improve Student Learning](https://ies.ed.gov/ncee/wwc/PracticeGuide/1). A referência orienta o desenho das lições.

## Anexo · Lista dos 130 exercícios

Cada linha apresenta o enunciado e o conceito trabalhado. Os exemplos resolvidos e as questões de aplicação ficam disponíveis no app após um erro.

### Mundo 1 · Fundamentos

| Fase e exercício | Formato | O que será cobrado |
|---|---|---|
| 1.1 · Primeiro programa Java · 1 | Prever saída | Qual saída aparece no console? • Ler a expressão antes de imprimir. |
| 1.1 · Primeiro programa Java · 2 | Ordenar código | Comente antes da primeira instrução. Imprima Oi e depois Java. • Executar instruções em ordem. |
| 1.1 · Primeiro programa Java · 3 | Completar código | Escolha os tokens que completam o código. • Formar um literal String. |
| 1.1 · Primeiro programa Java · 4 | Localizar erro | Toque na linha que lança a exceção. • Divisão inteira por zero. |
| 1.1 · Primeiro programa Java · 5 | Prever saída | Qual é a saída desta outra situação? • Imprimir outra mensagem. |
| 1.2 · Variáveis guardam valores · 1 | Prever saída | Qual saída aparece no console? • Atualizar com +=. |
| 1.2 · Variáveis guardam valores · 2 | Ordenar código | Declare idade e depois nome. Por fim, imprima nome. • Declarar e imprimir String. |
| 1.2 · Variáveis guardam valores · 3 | Completar código | Escolha os tokens que completam o código. • Inicializar um int. |
| 1.2 · Variáveis guardam valores · 4 | Localizar erro | Toque na linha que lança a exceção. • Evitar divisor zero. |
| 1.2 · Variáveis guardam valores · 5 | Simular variáveis | Observe o valor da variável após cada instrução destacada. • Acompanhar valores de tipos diferentes. |
| 1.3 · Operar e ler dados · 1 | Prever saída | Qual saída aparece no console? • Calcular resto e comparação. |
| 1.3 · Operar e ler dados · 2 | Ordenar código | Crie o Scanner, leia a idade e imprima o dobro dela. • Ler inteiro com Scanner. |
| 1.3 · Operar e ler dados · 3 | Completar código | Escolha os tokens que completam o código. • Usar % para obter o resto. |
| 1.3 · Operar e ler dados · 4 | Localizar erro | Toque na linha que lança a exceção. • Proteger a divisão de entrada zero. |
| 1.3 · Operar e ler dados · 5 | Simular variáveis | Observe o valor da variável após cada instrução destacada. • Rastrear operadores e booleanos. |
| 1.4 · Formatar o recibo da biblioteca · 1 | Prever saída | Qual recibo aparece? Acompanhe concatenação e printf na ordem das chamadas. • Concatenar texto e formatar números. |
| 1.4 · Formatar o recibo da biblioteca · 2 | Completar código | Complete o recibo com o especificador correto para o número do exemplar. • Escapar e formatar o recibo. |
| 1.4 · Formatar o recibo da biblioteca · 3 | Ordenar código | Ordene as linhas: calcule multa por dia atrasado e imprima o recibo com duas casas decimais. • Montar um recibo em ordem. |
| 1.4 · Formatar o recibo da biblioteca · 4 | Localizar erro | Qual linha lança exceção ao formatar o recibo? • Fazer cada especificador combinar com seu valor. |
| 1.4 · Formatar o recibo da biblioteca · 5 | Prever saída | O que o relatório imprime após incluir aspas e uma nova linha? • Escapar aspas sem imprimir a barra. |
| 1.5 · Converter com segurança · 1 | Prever saída | Qual valor o cálculo preserva ao dividir o custo por dois? • Evitar divisão inteira em valores monetários. |
| 1.5 · Converter com segurança · 2 | Completar código | Converta antes da divisão para preservar os centavos. • Converter antes de dividir. |
| 1.5 · Converter com segurança · 3 | Ordenar código | Ordene: calcule a média real de três preços, definindo uma taxa fixa. • Fixar taxa e preservar precisão. |
| 1.5 · Converter com segurança · 4 | Localizar erro | Qual linha causa exceção ao tentar calcular custo médio sem unidades? • Validar o divisor antes de calcular a média. |
| 1.5 · Converter com segurança · 5 | Prever saída | Quanto vale o orçamento depois da conversão e da precedência? • Aplicar precedência e constante. |

### Mundo 2 · Controle de fluxo

| Fase e exercício | Formato | O que será cobrado |
|---|---|---|
| 2.1 · Decidir com Java · 1 | Prever saída | Qual saída aparece no console? • Escolher um ramo. |
| 2.1 · Decidir com Java · 2 | Ordenar código | Declare saldo e monte um if/else que imprima sim para saldo positivo. • Ordenar: escolher um ramo. |
| 2.1 · Decidir com Java · 3 | Completar código | Escolha os tokens que completam o código. • Escolher um limite estrito. |
| 2.1 · Decidir com Java · 4 | Localizar erro | Toque na linha que lança uma exceção em execução. • Validar índice antes do acesso. |
| 2.1 · Decidir com Java · 5 | Simular variáveis | Observe o valor da variável após cada instrução destacada. • Escolher um ramo. |
| 2.2 · Repetir com while · 1 | Prever saída | Qual saída aparece no console? • Repetir com while. |
| 2.2 · Repetir com while · 2 | Ordenar código | Comece em 1, incremente até 3 e imprima apenas o valor final. • Ordenar: repetir com while. |
| 2.2 · Repetir com while · 3 | Completar código | Escolha os tokens que completam o código. • Parar quando a condição fica falsa. |
| 2.2 · Repetir com while · 4 | Localizar erro | Toque na linha que lança uma exceção em execução. • Manter o índice abaixo do tamanho. |
| 2.2 · Repetir com while · 5 | Simular variáveis | Observe o valor da variável após cada instrução destacada. • Repetir com while. |
| 2.3 · Contar com for · 1 | Prever saída | Qual saída aparece no console? • Controlar o for. |
| 2.3 · Contar com for · 2 | Ordenar código | Monte um for que imprima 1 e 2, um número por linha. • Ordenar: controlar o for. |
| 2.3 · Contar com for · 3 | Completar código | Escolha os tokens que completam o código. • Incluir o limite com <=. |
| 2.3 · Contar com for · 4 | Localizar erro | Toque na linha que lança uma exceção em execução. • Parar antes de length. |
| 2.3 · Contar com for · 5 | Simular variáveis | Observe o valor da variável após cada instrução destacada. • Controlar o for. |
| 2.4 · Validar dados antes de decidir · 1 | Prever saída | Qual categoria é impressa para idade 16? • Construir faixas sem sobreposição. |
| 2.4 · Validar dados antes de decidir · 2 | Completar código | Complete a condição que valida inclusive o limite superior 120. • Validar faixa antes de classificar. |
| 2.4 · Validar dados antes de decidir · 3 | Ordenar código | Ordene: valide idade, depois classifique-a e por fim imprima a categoria. • Validar antes de classificar. |
| 2.4 · Validar dados antes de decidir · 4 | Localizar erro | Qual linha lança exceção para idade 130 ao escolher a faixa? • Validar domínio antes de usar o índice. |
| 2.4 · Validar dados antes de decidir · 5 | Prever saída | A idade 121 deve ser rejeitada antes da categoria. O que imprime? • Interromper o fluxo para dado inválido. |
| 2.5 · Acumular totais com laços · 1 | Prever saída | Some vendas e pare ao encontrar -1. Qual total aparece? • Parar na sentinela sem somá-la. |
| 2.5 · Acumular totais com laços · 2 | Completar código | Teste a sentinela antes de incluir a venda no total. • Contar registros válidos. |
| 2.5 · Acumular totais com laços · 3 | Ordenar código | Ordene as instruções para parar em -1, acumular valores válidos e imprimir a soma. • Ordenar controle e atualização do acumulador. |
| 2.5 · Acumular totais com laços · 4 | Localizar erro | Qual linha causa exceção quando não há venda antes da sentinela? • Tratar conjunto vazio antes de calcular média. |
| 2.5 · Acumular totais com laços · 5 | Prever saída | Há dois dias com três vendas cada. Qual total calcula o laço aninhado? • Acumular em laços aninhados. |

### Mundo 3 · Orientação a objetos

| Fase e exercício | Formato | O que será cobrado |
|---|---|---|
| 3.1 · Criar métodos úteis · 1 | Prever saída | Qual valor o método devolve? • Retornar valor de método. |
| 3.1 · Criar métodos úteis · 2 | Ordenar código | Monte a chamada depois da declaração do método. • Ordenar: retornar valor de método. |
| 3.1 · Criar métodos úteis · 3 | Completar código | Complete a expressão de retorno. • Retornar o dobro. |
| 3.1 · Criar métodos úteis · 4 | Localizar erro | Toque na instrução que causa exceção em execução. • Detectar divisor zero na chamada. |
| 3.1 · Criar métodos úteis · 5 | Simular variáveis | Acompanhe o parâmetro e o retorno. • Revisar: retornar valor de método. |
| 3.2 · Criar objetos · 1 | Prever saída | Qual título o objeto guarda? • Construir e alterar objetos. |
| 3.2 · Criar objetos · 2 | Ordenar código | Monte a classe antes de instanciar o objeto. • Ordenar: construir e alterar objetos. |
| 3.2 · Criar objetos · 3 | Completar código | Complete a atribuição do atributo. • Copiar parâmetro para atributo. |
| 3.2 · Criar objetos · 4 | Localizar erro | Toque na instrução que lança exceção em execução. • Não desreferenciar null. |
| 3.2 · Criar objetos · 5 | Simular variáveis | Siga o estado do objeto após construção e alteração. • Revisar: construir e alterar objetos. |
| 3.3 · Referências e encapsulamento · 1 | Prever saída | Qual valor a mesma instância exibe? • Compartilhar referências. |
| 3.3 · Referências e encapsulamento · 2 | Ordenar código | Crie objeto, faça alias e leia o mesmo atributo. • Ordenar: compartilhar referências. |
| 3.3 · Referências e encapsulamento · 3 | Completar código | Complete a cópia da referência. • Criar um alias de referência. |
| 3.3 · Referências e encapsulamento · 4 | Localizar erro | Toque na linha que tenta acessar um objeto nulo. • Evitar acesso por referência nula. |
| 3.3 · Referências e encapsulamento · 5 | Simular referências | Siga cada atribuição e acompanhe qual objeto cada variável referencia. • Revisar: compartilhar referências. |
| 3.4 · Proteger o estado de uma conta · 1 | Prever saída | Qual saldo aparece após depósito válido e tentativa de depósito negativo? • Manter saldo por meio de operações públicas. |
| 3.4 · Proteger o estado de uma conta · 2 | Completar código | Rejeite valor inválido antes de alterar saldo. • Validar argumento antes de mudar estado. |
| 3.4 · Proteger o estado de uma conta · 3 | Ordenar código | Ordene a criação, o depósito validado e a leitura de saldo. • Usar a interface pública em sequência. |
| 3.4 · Proteger o estado de uma conta · 4 | Localizar erro | Qual chamada lança IllegalArgumentException e protege a invariante de saldo não negativo? • Rejeitar depósito inválido na fronteira pública. |
| 3.4 · Proteger o estado de uma conta · 5 | Prever saída | Quanto resta após dois depósitos válidos? • Preservar estado entre chamadas. |
| 3.5 · Compor objetos por comportamento · 1 | Prever saída | Qual valor retorna quando uma referência Custo aponta para Onibus? • Chamar comportamento pela interface. |
| 3.5 · Compor objetos por comportamento · 2 | Completar código | Declare que a classe fornece o contrato CustoEx. • Programar contra uma interface. |
| 3.5 · Compor objetos por comportamento · 3 | Ordenar código | Ordene: declare o contrato, implemente-o, crie a atividade e some o custo pelo tipo comum. • Compor código por contrato. |
| 3.5 · Compor objetos por comportamento · 4 | Localizar erro | Qual linha lança ClassCastException ao tentar tratar uma Guia como Onibus? • Evitar cast para implementação incompatível. |
| 3.5 · Compor objetos por comportamento · 5 | Prever saída | Duas implementações diferentes contribuem ao total via a interface. Qual valor sai? • Somar implementações por comportamento comum. |

### Mundo 4 · Arrays e algoritmos

| Fase e exercício | Formato | O que será cobrado |
|---|---|---|
| 4.1 · Percorrer vetores · 1 | Prever saída | Qual elemento está no índice 1? • Usar índices de vetor. |
| 4.1 · Percorrer vetores · 2 | Ordenar código | Percorra o vetor sem acessar além do fim. • Ordenar: usar índices de vetor. |
| 4.1 · Percorrer vetores · 3 | Completar código | Escolha o último índice válido. • Encontrar o último índice. |
| 4.1 · Percorrer vetores · 4 | Localizar erro | Toque na linha que lança exceção em execução. • Usar length menos um. |
| 4.1 · Percorrer vetores · 5 | Simular vetor | Inspecione algumas células e troque os valores nos índices 1 e 3. • Revisar: usar índices de vetor. |
| 4.2 · Ler uma matriz · 1 | Prever saída | Qual valor está na linha 1, coluna 0? • Acessar matriz por coordenadas. |
| 4.2 · Ler uma matriz · 2 | Ordenar código | Leia a célula [1][1] depois de criar a matriz. • Ordenar: acessar matriz por coordenadas. |
| 4.2 · Ler uma matriz · 3 | Completar código | Complete o acesso à segunda linha, primeira coluna. • Escolher linha e coluna a partir de zero. |
| 4.2 · Ler uma matriz · 4 | Localizar erro | Toque na linha que lança exceção em execução. • Validar a coluna da matriz. |
| 4.2 · Ler uma matriz · 5 | Simular variáveis | Atualize a soma percorrendo as células em ordem. • Revisar: acessar matriz por coordenadas. |
| 4.3 · Buscar e ordenar · 1 | Prever saída | Qual valor é impresso pela busca linear? • Buscar e ordenar. |
| 4.3 · Buscar e ordenar · 2 | Ordenar código | Ordene por seleção: encontre o menor e coloque no índice zero. • Ordenar: buscar e ordenar. |
| 4.3 · Buscar e ordenar · 3 | Completar código | Complete a condição que mantém o menor índice. • Atualizar o mínimo só para valor menor. |
| 4.3 · Buscar e ordenar · 4 | Localizar erro | Toque na linha que lança exceção em execução. • Manter o índice de busca dentro do vetor. |
| 4.3 · Buscar e ordenar · 5 | Simular vetor | Ordene o vetor por seleção e depois encontre o alvo com busca binária. • Revisar: buscar e ordenar. |
| 4.4 · Localizar dados sem perder o índice · 1 | Prever saída | O código do livro é 24. Qual índice será exibido? • Índice e conteúdo. |
| 4.4 · Localizar dados sem perder o índice · 2 | Completar código | Complete a atribuição para registrar a posição do código 5. • Guardar o índice encontrado. |
| 4.4 · Localizar dados sem perder o índice · 3 | Ordenar código | Monte uma busca que imprima -1 quando o código 8 estiver ausente. • Usar um marcador de ausência. |
| 4.4 · Localizar dados sem perder o índice · 4 | Localizar erro | A busca devolveu -1. Qual linha tenta usar essa posição como índice? • Conferir o resultado antes de acessar. |
| 4.4 · Localizar dados sem perder o índice · 5 | Prever saída | Há duas cópias do mesmo código. Que posição esta busca guarda? • Parar na primeira ocorrência. |
| 4.5 · Resumir dados de um vetor · 1 | Prever saída | Todas as temperaturas são negativas. Qual é a maior? • Inicializar extremos com um valor real. |
| 4.5 · Resumir dados de um vetor · 2 | Completar código | Complete a expressão para que a média preserve a parte decimal. • Converter antes da divisão. |
| 4.5 · Resumir dados de um vetor · 3 | Ordenar código | Monte o cálculo da soma das três temperaturas antes de imprimir. • Acumular em um laço. |
| 4.5 · Resumir dados de um vetor · 4 | Localizar erro | O sensor veio sem leituras. Qual linha tenta consultar o primeiro elemento? • Tratar amostra vazia. |
| 4.5 · Resumir dados de um vetor · 5 | Prever saída | Quais são os extremos da amostra quando há temperaturas repetidas? • Atualizar mínimo e máximo. |

### Mundo 5 · Estruturas de dados

| Fase e exercício | Formato | O que será cobrado |
|---|---|---|
| 5.1 · Pilhas e o topo · 1 | Prever saída | Qual saída aparece no console? • Manter LIFO na pilha. |
| 5.1 · Pilhas e o topo · 2 | Ordenar código | Empilhe 2, depois 7, desempilhe uma vez e imprima o topo restante. • Ordenar: manter lifo na pilha. |
| 5.1 · Pilhas e o topo · 3 | Completar código | Consulte o topo e, só depois, remova o elemento. • Completar: manter lifo na pilha. |
| 5.1 · Pilhas e o topo · 4 | Localizar erro | Toque na linha que tenta remover um item de uma pilha vazia. • Diagnosticar: manter lifo na pilha. |
| 5.1 · Pilhas e o topo · 5 | Simular estrutura | Empilhe 20, depois 30. Consulte o topo e remova uma vez. Confirme com 20 no topo. • Simular: manter lifo na pilha. |
| 5.2 · Atender em ordem · 1 | Prever saída | Qual saída aparece no console? • Manter FIFO na fila. |
| 5.2 · Atender em ordem · 2 | Ordenar código | Crie a fila, enfileire 4 e depois 8. Imprima o valor removido. • Ordenar: manter fifo na fila. |
| 5.2 · Atender em ordem · 3 | Completar código | Escolha os tokens que completam o código. • Consultar sem remover da fila. |
| 5.2 · Atender em ordem · 4 | Localizar erro | Toque na linha que remove sem verificar uma fila vazia. • Não remover de fila vazia. |
| 5.2 · Atender em ordem · 5 | Simular estrutura | Com capacidade 3 e início/fim no índice 2: enfileire 11 e 22, consulte, remova 11 e enfileire 33. Confira a volta do fim ao índice 0 e a ordem FIFO. • Simular: manter fifo na fila. |
| 5.3 · Conectar nós · 1 | Prever saída | Qual saída aparece no console? • Religar nós encadeados. |
| 5.3 · Conectar nós · 2 | Ordenar código | Declare No e inicialize head e novo, nessa ordem. Insira novo no início e imprima seu valor. • Ordenar: religar nós encadeados. |
| 5.3 · Conectar nós · 3 | Completar código | Escolha os tokens que completam o código. • Ligar o próximo nó. |
| 5.3 · Conectar nós · 4 | Localizar erro | Toque na linha que lança uma exceção em execução. • Verificar next antes de percorrer. |
| 5.3 · Conectar nós · 5 | Simular estrutura | Ligue o nó novo ao head antes de inserir; acrescente outro ao fim, percorra, remova o primeiro e continue seguindo prox até o nó 30. • Simular: religar nós encadeados. |
| 5.4 · Rastrear chamadas recursivas · 1 | Prever saída | Qual saída aparece no console? • Desempilhar chamadas recursivas. |
| 5.4 · Rastrear chamadas recursivas · 2 | Ordenar código | Monte a soma recursiva com o caso base primeiro. Imprima a soma de 1 até 2. • Ordenar: desempilhar chamadas recursivas. |
| 5.4 · Rastrear chamadas recursivas · 3 | Completar código | Escolha os tokens que completam o código. • Contar níveis até o caso base. |
| 5.4 · Rastrear chamadas recursivas · 4 | Localizar erro | Toque na linha recursiva que nunca alcança o caso base e causa StackOverflowError. • Fornecer entrada que alcance a base. |
| 5.4 · Rastrear chamadas recursivas · 5 | Simular estrutura | Empilhe fatorial(3), fatorial(2), fatorial(1); depois acompanhe os retornos até fatorial(3). • Simular: desempilhar chamadas recursivas. |
| 5.5 · Controlar desfazer com pilha · 1 | Prever saída | O editor registrou duas mudanças. Qual delas será desfeita primeiro? • Desfazer a operação mais recente. |
| 5.5 · Controlar desfazer com pilha · 2 | Completar código | Complete o comando para ver a mudança no topo sem desfazer nada. • Consultar sem consumir. |
| 5.5 · Controlar desfazer com pilha · 3 | Ordenar código | Registre as mudanças e desfaça a mudança de fonte. • Respeitar a sequência do histórico. |
| 5.5 · Controlar desfazer com pilha · 4 | Localizar erro | Qual linha lança NoSuchElementException ao desfazer com o histórico vazio? • Proteger uma pilha vazia. |
| 5.5 · Controlar desfazer com pilha · 5 | Prever saída | Depois de desfazer uma mudança e registrar outra, qual é o topo e o tamanho? • Rastrear topo e tamanho separadamente. |
| 5.6 · Escolher estrutura e ordenar registros · 1 | Prever saída | Qual é o vetor de notas após a primeira passada do Selection Sort? • Colocar o menor no início. |
| 5.6 · Escolher estrutura e ordenar registros · 2 | Completar código | Complete a comparação para procurar o menor na parte ainda não ordenada. • Comparar valores e guardar índices. |
| 5.6 · Escolher estrutura e ordenar registros · 3 | Ordenar código | Monte a preparação de um vetor de notas para a busca binária. • Ordenar antes de dividir o intervalo. |
| 5.6 · Escolher estrutura e ordenar registros · 4 | Localizar erro | Qual linha acessa a posição fora do vetor na busca pelo elemento central? • Definir limites válidos. |
| 5.6 · Escolher estrutura e ordenar registros · 5 | Prever saída | Quantas comparações são feitas nesta busca binária por 41? • Contar uma comparação por inspeção. |

