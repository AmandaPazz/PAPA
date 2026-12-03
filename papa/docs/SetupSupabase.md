# ⚙️ Configuração do Ambiente de Desenvolvimento (Supabase)

Para garantir a segurança do nosso projeto, não "commitamos" chaves de API no repositório. O projeto utiliza o pacote `flutter_dotenv` para gerenciar as credenciais.

## Como configurar o seu ambiente local:

1. Na raiz do projeto, localize o arquivo `.env.example`.
2. Faça uma cópia deste arquivo e renomeie a cópia exatamente para `.env`.
3. Olhe no grupo as credenciais do ambiente de **Desenvolvimento** e cole-as no seu arquivo `.env`:

SUPABASE_URL=https://...
SUPABASE_ANON_KEY=eyJhb...