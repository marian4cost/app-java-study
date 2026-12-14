# Relatório de QA — Sprint 1

**Java em Prática 1.0.1** · Flutter, SQLite local e Android

## Resultados da bateria

Em 14/12/2026, a análise Flutter terminou sem apontamentos, os **50 testes Flutter** passaram e o validador conferiu **16 lições e 143 cenários Java** no JDK 21.

Execute `flutter pub get` e `scripts/run_qa.sh` na raiz do app com JDK 21, Python com `jsonschema` e a biblioteca SQLite do sistema disponível para os testes Linux.

`AUTOMATIZADO (PASS)` refere-se aos cenários cobertos pela suíte. As verificações de sistema abaixo exigem Android físico ou emulador, conforme indicado.

| ID | Estado | Evidência ou procedimento |
| --- | --- | --- |
| QA-01 | AUTOMATIZADO (PASS) | Onboarding com quatro passos, escolha de meta e entrada na Trilha. O fluxo de widget usa dados locais. |
| QA-02 | AUTOMATIZADO (PASS) | A retomada do onboarding conserva a etapa e as escolhas. |
| QA-03 | AUTOMATIZADO (PASS) | Catálogo dos cinco mundos, ordem das fases, cadeado e pré-requisitos. |
| QA-04 | AUTOMATIZADO (PASS) | Progressão de 1.3 para 2.1, de 4.3 para 5.1, de 5.1 para 5.2 e fechamento do catálogo. |
| QA-05 | AUTOMATIZADO (PASS) | Correção dos cinco formatos da lição piloto, erros debitando vidas e toque duplo em Verificar. |
| QA-06 | AUTOMATIZADO (PASS) | A sessão para com zero vidas, abre a teoria e reinicia com cinco. Retomar guarda resposta e vidas. |
| QA-07 | AUTOMATIZADO (PASS) | Migração dos schemas anteriores, prévia com cancelamento, restauração em outra base SQLite e importação repetida sem duplicar dados. Arquivos adulterados são rejeitados e uma falha de gravação simulada reverte a transação inteira. |
| QA-08 | AUTOMATIZADO (PASS) | Os 16 JSONs são verificados pelo schema. O validador compila e executa os cenários do currículo no JDK 21. |
| QA-09 | AUTOMATIZADO (PASS) | Referências, `null`, limites de array, comparação e troca de valores, incluindo os cenários de exceção Java. |
| QA-10 | AUTOMATIZADO (PASS) | Pilha vazia, retorno da fila circular, religação de nós e retorno de `fatorial(3)`. |
| QA-11 | AUTOMATIZADO (PASS) | Filtro dos cartões, cópia de código, exemplo com `Scanner` e confirmação para trocar um rascunho. |
| QA-12 | AUTOMATIZADO (PASS) | Editor exercitado com executor controlado, incluindo saída, diagnóstico de compilação, entrada padrão e tempo. |
| QA-13 | AUTOMATIZADO (PASS) | Executor controlado simula requisição em andamento e falha de rede. O toque duplo dispara uma execução e código/entrada permanecem após falha. |
| QA-14 | AUTOMATIZADO (PASS) | Prioridade dos erros vencidos, teto de cinco questões, reposição de vidas e recompensa única de 15 XP. |
| QA-15 | AUTOMATIZADO (PASS) | Revisões de 1, 3, 7 e 14 dias, verificação do calendário da ofensiva e persistência das metas de 10, 15 e 25 minutos. |
| QA-16 | VALIDAÇÃO MANUAL NO APARELHO | Há testes de widget para fonte ampliada, viewport pequeno, teclado simulado e rótulos de acessibilidade. TalkBack, teclado real, ícone e splash precisam do Android. |

## Validação física complementar

No Android usado na sprint, a atualização do APK preservou 75 XP e três fases concluídas. Abri e cancelei os seletores de exportação e importação. O Android sugeriu o nome esperado para o backup. No Playground, conferi a indicação Java 17, o aviso de envio e a barra de símbolos com o teclado aberto. A restauração em outra base foi executada na suíte SQLite.

1. **QA-01 e QA-02 · Instalação e conectividade.** Em um aparelho ou perfil de teste, instale o APK, ative o modo avião antes da primeira abertura, avance duas etapas e feche o app. Retome, conclua a primeira lição e abra o cartão desbloqueado offline.
2. **QA-07 · Arquivo Android e mudança de assinatura.** Use dados de teste. No Perfil, exporte pelo seletor Android, confirme o arquivo em Downloads e faça uma cópia separada. Instale a versão com a assinatura de publicação em ambiente limpo. Conclua o onboarding, selecione o arquivo, confira XP, ofensiva e fases na prévia. Cancele uma vez, reabra e confirme. Reabra o app e compare a meta, vidas, rascunhos e revisão. Importe novamente e compare os totais.
3. **QA-11 a QA-13 · Rede real.** Abra o cartão de Operadores e Scanner e confirme o conteúdo em `stdin`. Execute o exemplo em rede, use modo avião e execute novamente. Verifique a mensagem de falha e a preservação de código e entrada. Reative a conexão e repita. Abra um recurso externo de um cartão.
4. **QA-15 · Virada do dia.** Em um aparelho de teste, conclua a revisão, deixe o app em segundo plano e avance para o dia civil seguinte. Volte ao app, confira retorno do atalho e registre atividade para verificar a ofensiva. Restaure a configuração automática de hora após o teste.
5. **QA-16 · Interface e TalkBack.** Abra Trilha, lição, simulador, Perfil e Playground com fonte maior e TalkBack. Confira anúncios de vidas, progresso, estado do simulador e botões. Abra o teclado Java, role os símbolos até `=` e insira um token. Confira a splash e o ícone na abertura a frio e a ausência de reset no Perfil do release.

A assinatura de publicação exige a chave correspondente. O APK de verificação com a chave de depuração serve para ensaiar o fluxo de instalação e validar o seletor Android.
