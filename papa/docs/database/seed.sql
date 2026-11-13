-- ============================================================================
-- SEED DE DADOS INICIAIS PARA TESTES (PAPA)
-- Pré-requisito: As tabelas do schema já devem estar criadas no banco.
-- ============================================================================

-- 1. USUÁRIO DE TESTE (Auth + Public)
INSERT INTO auth.users (id, email, encrypted_password, email_confirmed_at, created_at, updated_at)
VALUES (
  '11111111-1111-1111-1111-111111111111',
  'aluno.teste@uesb.edu.br',
  '$2a$10$abcdefghijklmnopqrstuv',
  now(),
  now(),
  now()
) ON CONFLICT (id) DO NOTHING;

INSERT INTO public.users (id, name, username, created_at)
VALUES (
  '11111111-1111-1111-1111-111111111111',
  'Aluno de Teste PAPA',
  'coder_iniciante',
  now()
) ON CONFLICT (id) DO NOTHING;


-- 2. PROBLEMAS (3 Problemas USACO Bronze adaptados)
INSERT INTO public.problems (id, topic, origin_url, contest, year, title, summary, difficulty, logic, created_at)
OVERRIDING SYSTEM VALUE VALUES
(
  1,
  'Ad-Hoc / Geometria 1D',
  'https://usaco.org/index.php?page=viewproblem2&cpid=567',
  'December',
  2015,
  'Pintura de Cerca',
  'Dois pintores pintam trechos de uma cerca reta. O primeiro pinta do ponto A até B, e o segundo do ponto C até D. Como os intervalos podem se sobrepor, queremos descobrir o comprimento total da cerca que recebeu tinta.',
  'easy',
  '1. Calcule o tamanho individual que cada um pintou: (B - A) e (D - C).\n2. Verifique se os dois intervalos se cruzam na reta.\n3. Se não houver cruzamento, basta somar os dois tamanhos.\n4. Se houver sobreposição, o trecho total coberto vai do menor início (mínimo entre A e C) até o maior fim (máximo entre B e D), ou subtraímos a interseção da soma total.',
  now()
),
(
  2,
  'Simulação',
  'https://usaco.org/index.php?page=viewproblem2&cpid=855',
  'December',
  2018,
  'Misturando Leite',
  'Temos três baldes com capacidades máximas diferentes e quantidades iniciais de leite. Despejamos o leite do balde 1 no 2, depois do 2 no 3, depois do 3 no 1, repetindo esse ciclo exatamente 100 vezes. Se o balde de destino encher, o restante permanece no balde de origem.',
  'easy',
  '1. Como são apenas 100 operações fixas, podemos simular passo a passo.\n2. Em cada despejo do balde Origem para o Destino, a quantidade transferida é o mínimo entre: tudo o que há na Origem e o espaço livre que ainda cabe no Destino.\n3. Subtraímos esse valor da Origem e somamos no Destino.\n4. Usamos o resto da divisão por 3 para alternar entre os baldes durante as 100 rodadas.',
  now()
),
(
  3,
  'Simulação',
  'https://usaco.org/index.php?page=viewproblem2&cpid=891',
  'January',
  2019,
  'Jogo das Conchas',
  'Uma pedrinha é escondida sob uma de três conchas numeradas (1, 2 ou 3). Em cada rodada, duas conchas são trocadas de posição e o jogador aponta para uma delas. Como não sabemos onde a pedrinha começou, queremos descobrir o número máximo de acertos possíveis se ela estivesse na melhor posição inicial.',
  'medium',
  '1. Existem apenas 3 lugares possíveis onde a pedrinha pode começar (concha 1, 2 ou 3).\n2. Testamos as 3 possibilidades separadamente do início ao fim.\n3. Para cada posição inicial escolhida, acompanhamos as trocas: se uma das conchas trocadas contém a pedrinha, atualizamos a posição atual dela.\n4. Contamos quantas vezes o palpite bateu com a posição atual e pegamos o maior resultado entre os 3 testes.',
  now()
);


-- 3. QUESTÕES DOS QUIZZES (3 por problema)
INSERT INTO public.questions (id, problem_id, question_order, statement, alternatives, correct, explanation, hint)
OVERRIDING SYSTEM VALUE VALUES
-- Problema 1
(
  1, 1, 1,
  'Por que não podemos simplesmente somar (B - A) + (D - C) em todos os casos?',
  '["Porque os valores podem ser negativos", "Porque se os intervalos se sobrepuserem, contaremos a parte em comum duas vezes", "Porque B pode ser menor que A", "Porque a cerca é circular"]'::jsonb,
  1,
  'Quando há interseção entre os dois intervalos, somar os tamanhos brutos contabiliza o trecho sobreposto em duplicidade.',
  'Pense no que acontece se os dois pintarem exatamente o mesmo metro da cerca.'
),
(
  2, 1, 2,
  'Dados dois intervalos [A, B] e [C, D] que se sobrepõem, como calcular onde começa e onde termina a interseção?',
  '["Começa em min(A, C) e termina em max(B, D)", "Começa em max(A, C) e termina em min(B, D)", "Começa em A e termina em D", "Basta calcular a média dos quatro pontos"]'::jsonb,
  1,
  'A parte comum a ambos só começa quando os dois já iniciaram (o maior entre A e C) e acaba assim que o primeiro deles termina (o menor entre B e D).',
  'Desenhe duas barras numa folha e veja onde o cruzamento começa e termina.'
),
(
  3, 1, 3,
  'Como os limites coordenados vão apenas de 0 a 100, qual seria uma forma alternativa de resolver usando um vetor booleano?',
  '["Ordenar os 4 números e pegar o do meio", "Marcar como verdadeiro cada unidade de A até B e de C até D num vetor de tamanho 100 e contar quantos ficaram marcados", "Usar busca binária no vetor", "Multiplicar A por D"]'::jsonb,
  1,
  'Por ter limites muito pequenos (até 100), simular cada unidade de comprimento em um array evita erros com fórmulas de intervalos.',
  'Lembre-se que 100 posições cabem facilmente na memória.'
),

-- Problema 2
(
  4, 2, 1,
  'Ao despejar leite do balde A para o balde B, qual é a quantidade exata que passa de um para o outro?',
  '["Sempre todo o leite do balde A", "A metade da soma dos dois baldes", "O menor valor entre a quantidade atual em A e o espaço livre restante em B", "A diferença entre as capacidades máximas de A e B"]'::jsonb,
  2,
  'Só podemos despejar até o balde A esvaziar OU até o balde B atingir sua capacidade máxima (o que acontecer primeiro).',
  'O que impede o leite de continuar caindo?'
),
(
  5, 2, 2,
  'Na centésima (100ª) operação de despejo, a transferência ocorrerá entre quais baldes?',
  '["Do balde 1 para o balde 2", "Do balde 2 para o balde 3", "Do balde 3 para o balde 1", "De todos para o balde 1"]'::jsonb,
  0,
  'O ciclo tem tamanho 3: (1->2), (2->3), (3->1). Como 99 é múltiplo de 3, a 99ª fecha o ciclo (3->1) e a 100ª reinicia do 1 para o 2.',
  'Observe o resto da divisão de 100 por 3.'
),
(
  6, 2, 3,
  'Qual a complexidade de simular as 100 operações diretamente uma por uma?',
  '["Muito lenta, exige otimização matemática", "Instantânea, pois 100 passos de tempo constante executam em fração de milissegundo", "Depende da capacidade dos baldes (que chega a 1 bilhão)", "Exponencial"]'::jsonb,
  1,
  'Fazer 100 iterações usando soma e subtração independe do volume de leite nos baldes e roda instantaneamente.',
  'Note que não transferimos gota por gota, mas sim o volume inteiro de cada passo de uma só vez.'
),

-- Problema 3
(
  7, 3, 1,
  'Como não sabemos onde a pedrinha estava no início, qual a estratégia principal para achar a pontuação máxima?',
  '["Chutar sempre a concha do meio", "Simular o jogo completo 3 vezes (uma para cada posição inicial possível) e pegar o maior número de acertos", "Contar apenas a concha que apareceu mais vezes nos palpites", "Fazer o caminho inverso de trás para frente"]'::jsonb,
  1,
  'Como só existem 3 posições iniciais possíveis, testar todas as hipóteses (força bruta + simulação) é simples e garante a resposta exata.',
  'Quantas conchas existem na mesa?'
),
(
  8, 3, 2,
  'Durante uma simulação em que a pedrinha está atualmente na concha 2, se a rodada troca as conchas 1 e 3, o que acontece com a pedrinha?',
  '["Ela vai para a concha 1", "Ela vai para a concha 3", "Ela permanece parada na concha 2", "O jogo reinicia"]'::jsonb,
  2,
  'Se a concha onde a pedrinha está não participou da troca daquela rodada, sua posição não muda.',
  'A concha 2 foi tocada nessa rodada?'
),
(
  9, 3, 3,
  'Quando o jogador ganha 1 ponto na nossa simulação?',
  '["Sempre que as conchas 1 e 2 são trocadas", "Quando o palpite da rodada (g) é igual à posição atual onde a pedrinha se encontra após a troca", "Quando o palpite é igual à posição onde a pedrinha estava antes da troca", "No final do jogo"]'::jsonb,
  1,
  'Na regra do problema, primeiro ocorre a troca das conchas e logo em seguida o jogador faz o palpite.',
  'Preste atenção na ordem dos eventos de cada linha do problema.'
);


-- 4. PROGRESSO CONSOLIDADO DO ALUNO
INSERT INTO public.problem_progression (id, user_id, problem_id, status, best_score, total_attempts, updated_at)
OVERRIDING SYSTEM VALUE VALUES
  (1, '11111111-1111-1111-1111-111111111111', 1, 'completed', 100.00, 2, now()),
  (2, '11111111-1111-1111-1111-111111111111', 2, 'in_progress', 33.33, 1, now());


-- 5. HISTÓRICO DE TENTATIVAS DO ALUNO
-- score_percentage é coluna gerada (calculada a partir de correct_count e total_questions),
-- por isso não entra no INSERT.
INSERT INTO public.problem_attempts (id, user_id, problem_id, attempt_number, correct_count, total_questions, time_seconds, created_at, updated_at, completed_at)
OVERRIDING SYSTEM VALUE VALUES
  (1, '11111111-1111-1111-1111-111111111111', 1, 1, 2, 3, 140,
    now() - interval '1 day',
    now() - interval '1 day' + interval '140 seconds',
    now() - interval '1 day' + interval '140 seconds'),
  (2, '11111111-1111-1111-1111-111111111111', 1, 2, 3, 3, 75,
    now() - interval '2 hours',
    now() - interval '2 hours' + interval '75 seconds',
    now() - interval '2 hours' + interval '75 seconds'),
  (3, '11111111-1111-1111-1111-111111111111', 2, 1, 1, 3, 180,
    now() - interval '10 minutes',
    now() - interval '10 minutes' + interval '180 seconds',
    now() - interval '10 minutes' + interval '180 seconds');


-- 6. RESPOSTAS INDIVIDUAIS DE CADA TENTATIVA
INSERT INTO public.question_attempts (id, attempt_id, question_id, selected_option, is_correct)
OVERRIDING SYSTEM VALUE VALUES
  -- Tentativa 1 (Problema 1): acertou Q1 e Q2, errou Q3
  (1, 1, 1, 1, true),
  (2, 1, 2, 1, true),
  (3, 1, 3, 0, false),
  
  -- Tentativa 2 (Problema 1): acertou todas
  (4, 2, 1, 1, true),
  (5, 2, 2, 1, true),
  (6, 2, 3, 1, true),

  -- Tentativa 3 (Problema 2): acertou Q4, errou Q5 e Q6
  (7, 3, 4, 2, true),
  (8, 3, 5, 1, false),
  (9, 3, 6, 0, false);


-- 7. SINCRONIZAÇÃO DOS CONTADORES DE AUTO-INCREMENTO (SEQUENCES)
SELECT setval(pg_get_serial_sequence('public.problems', 'id'), (SELECT MAX(id) FROM public.problems));
SELECT setval(pg_get_serial_sequence('public.questions', 'id'), (SELECT MAX(id) FROM public.questions));
SELECT setval(pg_get_serial_sequence('public.problem_progression', 'id'), (SELECT MAX(id) FROM public.problem_progression));
SELECT setval(pg_get_serial_sequence('public.problem_attempts', 'id'), (SELECT MAX(id) FROM public.problem_attempts));
SELECT setval(pg_get_serial_sequence('public.question_attempts', 'id'), (SELECT MAX(id) FROM public.question_attempts));
