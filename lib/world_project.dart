class ProjectCase {
  const ProjectCase({
    required this.input,
    required this.expected,
    required this.diagnosis,
  });
  final String input;
  final String expected;
  final String diagnosis;
}

class WorldProject {
  const WorldProject({
    required this.title,
    required this.objective,
    required this.example,
    required this.hints,
    required this.starterCode,
    required this.cases,
  });

  final String title;
  final String objective;
  final String example;
  final List<String> hints;
  final String starterCode;
  final List<ProjectCase> cases;
}

const Map<String, WorldProject> worldProjects = {
  'fundamentos': WorldProject(
    title: 'Calculadora de viagem',
    objective:
        'Leia dois inteiros positivos: distância em quilômetros e consumo em km/L. Imprima, nesta ordem, a distância dividida pelo consumo com duas casas decimais e a quantidade inteira de litros necessária, arredondada para cima. Cada resultado deve ocupar uma linha e a casa decimal deve usar ponto.',
    example: 'Entrada: 350 12\nSaída:\n29.17\n30',
    hints: [
      'Use Scanner para ler os dois inteiros.',
      'Use printf com Locale.US e %.2f para formatar a divisão com ponto decimal.',
      'Arredonde litros com Math.ceil(distancia / (double) consumo).',
    ],
    starterCode: '''import java.util.Scanner;

public class Main {
    public static void main(String[] args) {
        Scanner scanner = new Scanner(System.in);
        int distancia = scanner.nextInt();
        int consumo = scanner.nextInt();
        // Calcule e imprima os dois resultados.
    }
}''',
    cases: [
      ProjectCase(
        input: '350 12\n',
        expected: '29.17\n30',
        diagnosis: 'Verifique a divisão decimal e o arredondamento para cima.',
      ),
      ProjectCase(
        input: '100 10\n',
        expected: '10.00\n10',
        diagnosis:
            'Quando a divisão é exata, o arredondamento não deve aumentar o total.',
      ),
      ProjectCase(
        input: '1 3\n',
        expected: '0.33\n1',
        diagnosis:
            'A divisão precisa preservar casas decimais antes de arredondar litros.',
      ),
    ],
  ),
  'controle': WorldProject(
    title: 'Contagem de temperaturas',
    objective:
        'Leia N (1 a 100), seguido por N temperaturas inteiras. Conte quantas são FRIO (<15), AMENO (15 a 25 inclusive) e QUENTE (>25). Imprima três linhas exatamente neste formato: FRIO: x, AMENO: y, QUENTE: z.',
    example: 'Entrada: 4 14 15 25 26\nSaída:\nFRIO: 1\nAMENO: 2\nQUENTE: 1',
    hints: [
      'Leia N e processe exatamente N valores em um laço.',
      'Para cada temperatura, incremente somente um dos três contadores.',
      'Inclua 15 e 25 na faixa AMENO.',
    ],
    starterCode: '''import java.util.Scanner;

public class Main {
    public static void main(String[] args) {
        Scanner scanner = new Scanner(System.in);
        int n = scanner.nextInt();
        int frio = 0, ameno = 0, quente = 0;
        // Leia N temperaturas, classifique cada uma e imprima os contadores.
    }
}''',
    cases: [
      ProjectCase(
        input: '4 14 15 25 26\n',
        expected: 'FRIO: 1\nAMENO: 2\nQUENTE: 1',
        diagnosis: 'Confira as duas fronteiras: 15 e 25 contam como AMENO.',
      ),
      ProjectCase(
        input: '3 15 15 15\n',
        expected: 'FRIO: 0\nAMENO: 3\nQUENTE: 0',
        diagnosis:
            'O laço deve processar todas as N temperaturas, mesmo quando caem na mesma faixa.',
      ),
      ProjectCase(
        input: '1 -10\n',
        expected: 'FRIO: 1\nAMENO: 0\nQUENTE: 0',
        diagnosis:
            'N pode ser 1; processe o único valor e não deixe contadores sem inicialização.',
      ),
      ProjectCase(
        input: '2 26 100\n',
        expected: 'FRIO: 0\nAMENO: 0\nQUENTE: 2',
        diagnosis:
            'Cada temperatura deve contribuir uma vez para a faixa correta.',
      ),
    ],
  ),
  'poo': WorldProject(
    title: 'Ficha de personagem',
    objective:
        'Crie a classe Personagem com campos nome (String) e energia (int), construtor para os dois campos e método agir() que retorna "<nome> agiu com <energia> de energia". No main, leia nome e energia e imprima o retorno de agir().',
    example: 'Entrada: Lia 7\nSaída: Lia agiu com 7 de energia',
    hints: [
      'Declare Personagem fora da classe Main.',
      'O construtor recebe e guarda os dois campos.',
      'agir() deve retornar uma String; imprima essa chamada no main.',
    ],
    starterCode: '''import java.util.Scanner;

class Personagem {
    // Declare campos, construtor e agir().
}

public class Main {
    public static void main(String[] args) {
        Scanner scanner = new Scanner(System.in);
        String nome = scanner.next();
        int energia = scanner.nextInt();
        // Crie um Personagem e imprima agir().
    }
}''',
    cases: [
      ProjectCase(
        input: 'Lia 7\n',
        expected: 'Lia agiu com 7 de energia',
        diagnosis:
            'Confira a montagem da frase e o uso dos campos da instância.',
      ),
      ProjectCase(
        input: 'Ravi 0\n',
        expected: 'Ravi agiu com 0 de energia',
        diagnosis: 'Energia zero deve ser exibida sem alterar o texto.',
      ),
      ProjectCase(
        input: 'Noa 25\n',
        expected: 'Noa agiu com 25 de energia',
        diagnosis: 'Leia a energia inteira completa e use o valor do objeto.',
      ),
    ],
  ),
  'estaticas': WorldProject(
    title: 'Resumo do vetor',
    objective:
        'Leia N (1 a 100), seguido por N inteiros. Armazene os valores em int[]. Implemente em VetorUtil os métodos static int minimo(int[] valores), static int maximo(int[] valores) e static double media(int[] valores), e chame-os no main. Imprima mínimo, máximo e média aritmética com duas casas decimais, cada um em uma linha. Formate a média com ponto decimal.',
    example: 'Entrada: 3 2 8 5\nSaída:\n2\n8\n5.00',
    hints: [
      'O primeiro número informa o tamanho do vetor; leia depois exatamente N elementos.',
      'Inicialize mínimo e máximo com o primeiro elemento, útil inclusive para dados negativos.',
      'Use Locale.US no printf para garantir ponto decimal.',
    ],
    starterCode: '''import java.util.Scanner;

class VetorUtil {
    // Implemente minimo, maximo e media como métodos estáticos.
}

public class Main {
    public static void main(String[] args) {
        Scanner scanner = new Scanner(System.in);
        int n = scanner.nextInt();
        int[] valores = new int[n];
        // Leia N valores e imprima mínimo, máximo e média.
    }
}''',
    cases: [
      ProjectCase(
        input: '1 -7\n',
        expected: '-7\n-7\n-7.00',
        diagnosis:
            'Um vetor pode conter apenas um elemento negativo; inicialize extremos com o próprio vetor.',
      ),
      ProjectCase(
        input: '5 4 4 4 4 4\n',
        expected: '4\n4\n4.00',
        diagnosis: 'Valores repetidos devem preservar o mesmo mínimo e máximo.',
      ),
      ProjectCase(
        input: '4 -9 0 12 -3\n',
        expected: '-9\n12\n0.00',
        diagnosis:
            'O vetor pode misturar negativos e positivos; some todos os itens e divida por N.',
      ),
      ProjectCase(
        input: '3 -2 -5 -1\n',
        expected: '-5\n-1\n-2.67',
        diagnosis:
            'Não inicialize mínimo e máximo em zero quando todos os valores são negativos.',
      ),
    ],
  ),
  'ed1': WorldProject(
    title: 'Pilha de caixas',
    objective:
        'Leia N (0 a 100), seguido por N códigos inteiros que serão empilhados nessa ordem. Use uma pilha LIFO com java.util.ArrayDeque e imprima os códigos removidos, um por linha. Se N for 0, imprima VAZIA.',
    example: 'Entrada: 3 4 8 2\nSaída:\n2\n8\n4',
    hints: [
      'Crie Deque<Integer> pilha = new ArrayDeque<>();',
      'Empilhe cada código com push e remova com pop enquanto a pilha não estiver vazia.',
      'Trate N igual a zero separadamente e imprima VAZIA.',
    ],
    starterCode: '''import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Scanner;

public class Main {
    public static void main(String[] args) {
        Scanner scanner = new Scanner(System.in);
        Deque<Integer> pilha = new ArrayDeque<>();
        int n = scanner.nextInt();
        // Leia N códigos, empilhe-os e imprima a remoção em ordem LIFO.
    }
}''',
    cases: [
      ProjectCase(
        input: '3 4 8 2\n',
        expected: '2\n8\n4',
        diagnosis: 'A remoção deve inverter a ordem de inserção.',
      ),
      ProjectCase(
        input: '4 5 5 5 5\n',
        expected: '5\n5\n5\n5',
        diagnosis:
            'Itens repetidos ocupam posições distintas; processe todos os N itens.',
      ),
      ProjectCase(
        input: '0\n',
        expected: 'VAZIA',
        diagnosis: 'Trate a pilha vazia antes de tentar remover o topo.',
      ),
      ProjectCase(
        input: '3 -1 0 7\n',
        expected: '7\n0\n-1',
        diagnosis:
            'A pilha aceita valores negativos e deve removê-los em ordem LIFO.',
      ),
    ],
  ),
};
