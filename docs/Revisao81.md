# Revisão 8.1 • estrutura e autenticação

Base recebida em 28/12/2026, com 142 arquivos. Nenhum par de arquivos tinha conteúdo idêntico byte a byte. As redundâncias eram de responsabilidade, compatibilidade e código gerado pelo template.

## O que aconteceu com os modelos?

`frontend/javascript/paginas/tipos/modelos.ts` tinha apenas um comentário e uma reexportação para `../paginas/pacientes/Modelos`. Nesse nível o caminho resolveria para `paginas/paginas/pacientes`. Não havia importadores. Mesmo assim, o TypeScript o incluía pelo `include` do projeto e falhava com TS2307. Retirei esse arquivo.

O `Modelos.ts` de pacientes era o arquivo efetivo. Ele também definia serviços, agendamentos, prontuários, credenciais, navegação e os dados da clínica. O nome igual em domínios diferentes é útil quando cada arquivo descreve os dados daquele domínio.

| Local a partir de `frontend/javascript/paginas` | O que contém agora |
|---|---|
| `pacientes/Modelos.ts` | Paciente, formulário, situação e vínculo |
| `servicos/Modelos.ts` | Serviço, categoria e formulário |
| `agendamentos/Modelos.ts` | Agendamento, situação, modalidade e formulário |
| `prontuarios/Modelos.ts` | Prontuário, registro clínico, categorias e situações |
| `avaliacoes/Modelos.ts` | Critérios e avaliações, antes em Tipos.ts |
| `documentos/Modelos.ts` | Documentos e anexos, antes em Tipos.ts |
| `financeiro/Modelos.ts` e `Valores.ts` | Contratos e cálculos em centavos, respectivamente |
| `compartilhado/Clinica.ts` | Agregação DadosClinica e navegação Tela |
| `compartilhado/ClienteHttp.ts` | Transporte, sessão, Perfil, CSRF, erros e downloads |

## Inventário dos 17 caminhos retirados

- Quatro atalhos ou clientes antigos em `frontend/javascript`. Saíram `paginas/tipos/modelos.ts`, `servicos/api.ts`, `helpers/ClienteDemo.ts` e `paginas/compartilhado/ClienteDemo.ts`. O primeiro cliente de demonstração lia uma senha que o tipo já não mantinha (TS2339) e omitia cookies. O segundo apenas delegava as chamadas e estava sem consumidores.
- A antiga `paginas/servicos/Api.ts` foi dividida em ApiPacientes, ApiServicos, ApiAgendamentos e ApiProntuarios, de acordo com o padrão das APIs mais novas. Saíram os três caminhos `Tipos.ts` detalhados acima.
- Em `frontend/css` saiu o intermediário `index.css`. Main importa `global.css` diretamente. O tema agora é `FrutigerAero.css`. Os estilos que Avaliações, Documentos e Financeiro usavam ficam em `componentes/Modulos.css`. A folha de Financeiro virou `PainelFinanceiro.css` para evitar uma troca só de maiúscula no Git do Windows.
- Em `frontend/recursos` saíram cinco arquivos do Vite sem uso. Eram `assets/hero.png`, `assets/react.svg`, `assets/vite.svg`, `publico/favicon.svg` e `publico/icons.svg`. O logotipo da Gabriela permanece importado e versionado pelo Vite. Desativei a cópia automática de uma pasta public inexistente.

Os arquivos de código e os estilos de tela seguem PascalCase. Permanecem as pastas minúsculas, `global.css` como base de tokens, o nome físico da marca e as convenções de index.html, Maven, Vite, TypeScript, Spring, npm e Flyway. Os dois tsconfig de aplicação e de Node cobrem contextos diferentes. O tsconfig raiz continua ajudando o editor. Os dois caches de TypeScript são escritos em `node_modules/.tmp` na raiz. Um cache ignorado de builds anteriores pode permanecer em `application/config/node_modules`.

## O que a versão recebida já tinha

- Spring Boot 4.1.2, Java 21, Maven Wrapper 3.10.0. O JAR vem de `application/backend/artefatos`. A classe inicial continua em `application/backend/start/java` e os domínios em `backend/start/main/java`.
- React 19.3.1, TypeScript 7.0.2 e Vite 8.3.8 no lockfile. Entrada em `application/frontend/start` e build em `application/frontend/artefatos`. Não houve alteração nas dependências.
- Flyway V1 com 15 tabelas da aplicação e V2 com a restrição de sobreposição. Ambas inalteradas. A configuração de banco local foi preservada.
- Bootstrap, BCrypt 12, sessão em memória, rotação de ID e CSRF, configuração por perfil, autoria e auditoria de login já existiam. O Spring não iniciava com o perfil de sessão no teste original por ambiguidade entre `origensPermitidas` e `mvcHandlerMappingIntrospector`. O filtro agora seleciona explicitamente o primeiro bean.
- O React tinha login, mas as quatro APIs de avaliações, documentos, arquivos e financeiro ainda importavam o transporte Basic. Agora todas as áreas usam o mesmo cookie. Deixei a propriedade `status` de ErroApi declarada na classe para satisfazer `erasableSyntaxOnly` (TS1294).
- Mantive o perfil Java `demo` para compatibilidade local. Seus beans e autor fictício têm outra finalidade. O React atual requer `dev` ou `prod`. Nunca ative `demo` junto com a homologação.
- O formulário de troca de senha continua fora da interface. O endpoint existe. As contas ativas têm o mesmo alcance. A sessão expira no servidor e a interface volta ao login ao receber uma recusa de sessão. O limite de tentativas em memória é local ao processo.

## Testes e limites

| Teste | Resultado |
|---|---|
| Frontend original | Reproduzidos TS2307, TS2339 e TS1294 |
| Backend original em banco descartável | Empacotou com testes pulados. Com clean verify, falhou ao criar o filtro CORS |
| Frontend revisado | npm ci, verificação de nomes, lint, TypeScript e Vite passaram. 41/41 fontes, estilos e imagens alcançados a partir de Main. 73 nomes Java conferidos, incluindo o teste |
| Backend revisado | clean verify com o teste de contexto do projeto aprovado em PostgreSQL 17.7, papel sem superusuário. Migrações aplicadas e validação JPA concluída |
| Ensaio local com dados fictícios | Chromium em 390 × 844, HTTPS local com certificado de teste, Caddy adaptado para loopback e o JAR no perfil prod. 21 verificações HTTP antes do reinício e 12 depois. Login pela tela, teste de cookie e CSRF, navegação e logout. Cadastros via API, prontuário e registro, avaliação, documento, anexo, cobrança e pagamento. Segundo login sem bootstrap, paciente e anexo preservados, download anônimo recusado |
| Infraestrutura | Compose validado com e sem conector, redes e volumes comparados, Caddy validado, Bash e ShellCheck conferidos. PowerShell executado em Linux. Fluxo de operação simulado com Docker e Access substituídos por simuladores. Não houve execução dos contêineres na VPS, DNS, Access real ou teste de carga |

O ensaio de navegador foi realizado em ambiente temporário. Ele não corresponde a 33 testes JUnit nem a uma auditoria clínica. `npm run estrutura` verifica referências estáticas relativas da arquitetura atual e sugere revisão para recursos não alcançados. Carregamento dinâmico pode exigir conferência manual. Nenhum arquivo é apagado por esse comando.

## Pontos de conflito para revisar

1. `App.tsx`, `Main.tsx`, os componentes que importam modelos, os antigos clientes e as páginas que usavam `credenciais` precisam entrar no mesmo commit.
2. `SegurancaConfig.java`, `TratadorErros.java`, `AutenticacaoController.java` e os YAML de dev e prod devem acompanhar a mudança. O limite de upload é de 8 MiB por arquivo e 9 MB na configuração da requisição multipart.
3. `application/docker/Dockerfile.backend` agora recebe o JAR pronto em um contexto separado. A chamada antiga com o repositório inteiro como contexto deixa de valer. O publicador cria o contexto correto.
4. O script não altera `application.yaml`, o pom, os dados nem as migrations. O banco local e a VPS são independentes.
