# Banco de dados do PAPA

Referência técnica do banco, para quem mexe nele ou precisa consultá-lo. Diagrama e dicionário de dados (colunas, tipos, restrições de cada tabela) estão no PDF desta pasta: `database-documentation.pdf`. Este arquivo não repete o PDF. Traz o que ele não tem: situação atual, convenções, acesso, segurança e pendências.

Última verificação no banco: 12/11/2026.

## O que é

PostgreSQL no Supabase (projeto `Papa-db`, região us-east-1, Postgres 17). São 6 tabelas em `public` (`users`, `problems`, `questions`, `problem_progression`, `problem_attempts`, `question_attempts`) mais a `auth.users`, nativa do Supabase. O app Flutter acessa pelo pacote `supabase_flutter`.

| Arquivo | Para que serve |
| --- | --- |
| `schema.sql` | Estrutura das tabelas. Fonte da verdade. Rodar primeiro. |
| `seed.sql` | Dados de teste (1 aluno fictício, 3 problemas, 9 perguntas, tentativas de exemplo). Rodar depois. |
| `database-documentation.pdf` | Diagrama e dicionário de dados. |

## Situação atual

- **Dados:** 3 problemas do seed (ids 1 a 3, 3 perguntas cada) e 1 problema real, "Onde eu estou?" (id 4, 4 perguntas), cadastrado como teste do fluxo de cadastro.
- **Segurança (RLS):** só `problems` tem policy, de leitura pública (`Permitir leitura publica dos problemas`). As outras tabelas não têm policy, então pelo app `questions` volta vazia e nada é gravado. Proposta na seção "RLS proposta".
- **Login:** ainda não existe no app. Salvar tentativas e progresso depende dele, porque `problem_attempts` e `problem_progression` apontam para `users`, que aponta para `auth.users`.
- **Cadastro de conteúdo:** manual, pelo SQL Editor, a partir da planilha do time. O fluxo (autor, revisor, status) está descrito no ClickUp, anexado à tarefa de verificação da API da USACO; os nomes de campos de lá estão desatualizados, vale o `schema.sql`. Não existe tela de cadastro no app.

## Acesso

O painel (SQL Editor e Table Editor) exige convite: o dono do projeto convida em Organization > Team, com papel Developer. Sem convite, só o app acessa, e apenas o que a RLS libera.

## Convenções

O que o schema não impede e o time precisa respeitar:

- `difficulty`: `easy`, `medium` ou `hard`.
- `topic`: padrão do time, em inglês: `simulation`, `sorting`, `complete_search`, `two_pointers`, `prefix_sum`, `ad_hoc`, `greedy`, `recursion`, `other`.
- `contest` e `year`: crédito da fonte (ex.: `December` e `2019`). Formato curto, como no seed. Padrão ainda a confirmar com o grupo.
- `origin_url`: link do problema original. O texto do enunciado não é copiado, só reescrito com palavras do time.
- `questions.correct` é o índice (0 a 3), não a letra: A = 0, B = 1, C = 2, D = 3.
- `questions.alternatives` é uma lista JSON com exatamente 4 textos. De 3 a 5 perguntas por problema.
- `logic` usa quebra de linha real. O `seed.sql` grava `\n` literal, e por isso o texto aparece quebrado no app (ver pendências).
- Não informar `id` ao inserir problemas e perguntas: o banco gera. Também não enviar `score_percentage`, que é calculada.
- Todas as chaves estrangeiras têm `ON DELETE CASCADE`: apagar um problema apaga suas perguntas, tentativas e progresso.

## Modelo de INSERT

Cadastra um problema e suas perguntas de uma vez, sem informar ids:

```sql
with p as (
  insert into public.problems
    (topic, origin_url, contest, year, title, summary, difficulty, logic)
  values (
    $$simulation$$, $$https://usaco.org/...$$, $$December$$, 2019,
    $$Título$$, $$Resumo com palavras do time.$$, 'easy',
    $$1. Primeiro passo.
2. Segundo passo.$$
  )
  returning id
)
insert into public.questions
  (problem_id, question_order, statement, alternatives, correct, explanation, hint)
select p.id, v.o, v.s, v.a, v.c, v.e, v.h
from p, (values
  (1, $$Enunciado?$$::text,
      jsonb_build_array($$A$$, $$B$$, $$C$$, $$D$$), 1,
      $$Por que a B está certa.$$::text, $$Dica opcional$$::text)
) as v(o, s, a, c, e, h);
```

O `$$ ... $$` evita problema com apóstrofos nos textos. Conferir depois:

```sql
select p.id, p.title, count(q.id) as perguntas
from public.problems p
left join public.questions q on q.problem_id = p.id
group by p.id, p.title order by p.id;
```

## RLS proposta

Não aplicada. Para o time do banco avaliar. Sem aluno logado (`auth.uid()`), tentativas não são salvas.

```sql
alter table public.questions enable row level security;
create policy "questions_leitura_publica" on public.questions
  for select using (true);

alter table public.users enable row level security;
create policy "users_proprio" on public.users
  for all using (auth.uid() = id) with check (auth.uid() = id);

alter table public.problem_attempts enable row level security;
create policy "attempts_proprio" on public.problem_attempts
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

alter table public.problem_progression enable row level security;
create policy "progression_proprio" on public.problem_progression
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

alter table public.question_attempts enable row level security;
create policy "question_attempts_proprio" on public.question_attempts
  for all using (
    exists (select 1 from public.problem_attempts a
            where a.id = attempt_id and a.user_id = auth.uid())
  ) with check (
    exists (select 1 from public.problem_attempts a
            where a.id = attempt_id and a.user_id = auth.uid())
  );
```

Gravar em `problems` e `questions` fica sem policy de propósito: o cadastro é feito pelo SQL Editor, que ignora a RLS.

## O que não vai pro Git

| Item | No Git? |
| --- | --- |
| `schema.sql`, `seed.sql`, este arquivo e o PDF | sim (o seed só tem dados fictícios) |
| `papa/.env.example` (nomes das variáveis, sem valores) | sim |
| `papa/.env` (URL do projeto e anon key) | não |
| `service_role key` | nunca: ignora toda a RLS |
| Senha do banco e dumps com dados reais de alunos | nunca |

O `.env` é listado como asset do app e vai dentro do aplicativo compilado. Por isso o app só pode ter a anon key. Como montar o `.env` local: `../SetupSupabase.md`.

## Pendências

- Aplicar as policies de RLS (time do banco).
- Definir quem cria a linha em `public.users` quando um aluno se cadastra. O schema não tem trigger: sem isso, o login cria `auth.users` mas as tentativas falham pela chave estrangeira.
- Tela de login (tarefa de onboarding e autenticação).
- Corrigir o `logic` dos 3 problemas do seed (`\n` literal).
- Padronizar o problema 4 ao padrão do time: `topic` e `contest` foram cadastrados como "Busca Completa" e "USACO 2019 December Contest, Bronze".
- Decidir se `origin_url` ganha índice único, para não cadastrar o mesmo problema duas vezes.
- Ideia em aberto: apresentar o problema no formato das provas (SBC/ICPC: descrição, entrada, saída, exemplo). Hoje o `summary` é um texto só e exigiria campos novos.
- O aluno de teste do seed (`aluno.teste@uesb.edu.br`) existe no banco compartilhado e não tem senha válida. Serve só para testes.
