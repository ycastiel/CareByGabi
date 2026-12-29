# Homologação privada na X-Datacenter

O objetivo desta etapa é uma revisão persistente para a Gabi com dados inteiramente fictícios. O endereço depende de um domínio sob seu controle. A publicação externa exige uma decisão separada. Os scripts não alteram o Casados & Enrolados.

## 1. O que vai para a VPS

| Item | Revisão privada | Produção futura |
|---|---|---|
| Git | desenvolvimento, commit local com árvore limpa | main, sem publicação automática |
| Projeto Compose | carebygabi-teste | carebygabi, somente exemplo |
| Diretório | /srv/aplicacoes/carebygabi-teste | /srv/aplicacoes/carebygabi, reservado |
| Entrada | Cloudflare Access e túnel próprio, iniciado à parte | Nenhuma rota ou conector |
| Dados | PostgreSQL 17 e anexos privados em volumes próprios | Sem banco, usuários ou volumes criados |
| Configuração | Homologacao.env.example | Producao.env.example |

O build é local. Apenas o JAR, o site compilado e os arquivos operacionais entram no pacote remoto. A VPS prepara a imagem da API a partir do JAR. O contexto Docker contém o Dockerfile e o JAR. O banco e a API ficam em rede interna, a API e o web em outra. O conector enxerga o web pela rede de entrada e tem uma rede de saída. Nenhum serviço do CareByGabi publica portas do host.

O Caddy interno serve o site e preserva `/api` na mesma origem HTTPS. O Spring usa o perfil `prod` para cookies Secure, sessão em memória de 30 minutos e validação JPA. Uma réplica Java. O banco da revisão continua independente. `SPRING_DATASOURCE_URL` e `SPRING_DATASOURCE_USERNAME` substituem localhost e postgres no contêiner. O usuário `care` é dono apenas do banco da aplicação nesta instância, sem superusuário. A pasta de anexos é `/dados/anexos`. O proxy bloqueia o Actuator, usado apenas para saúde da API.

## 2. Ensaio antes de subir

No Windows, use PowerShell, Node 24, JDK 21, Git, tar e OpenSSH. Rode na raiz do repositório com as alterações revisadas e commitadas. Use o usuário e o IP do documento privado, sem compartilhar a chave. O padrão de chave é `$HOME\.ssh\xdc_vps`. O SSH exige uma identidade do servidor já conhecida. Caso falte, confirme a impressão digital pelo painel do provedor antes de aceitar uma nova chave.

```powershell
$publicador = ".\application\vps\Publicar.ps1"
& $publicador
$servidor = Read-Host "Informe usuario@host da VPS"
& $publicador -Acao Conferir -Servidor $servidor
```

Confira a conexão da Noemi antes e depois. O levantamento anterior indicava 4 vCPUs, 7,8 GiB de RAM e 86 GB livres no disco. São dados históricos. Use os números atuais de `Conferir`, em especial memória disponível, swap e espaço no disco do Docker. Estimei limites de 1024 MiB para a API, 640 para o banco, 128 para o web e 192 para o conector. Como margem inicial ajustável, o script interrompe a implantação com menos de 2304 MiB disponíveis ou 6 GiB livres em /srv. Verifique também o espaço para anexos e cópias. Se houver pressão de memória, mantenha a revisão local e não interrompa o casamento.

Para verificar com testes, crie uma vez no PostgreSQL local uma base **descartável e vazia** chamada `carebygabi_verificacao`. Use o pgAdmin ou, se psql estiver instalado e a base ainda não existir, execute o primeiro comando abaixo. Não use o banco do consultório.

```powershell
psql -h 127.0.0.1 -U postgres -d postgres -c "CREATE DATABASE carebygabi_verificacao"
& $publicador -Acao Compilar -Verificar
```

O script pede a senha local oculta. Se usar outro dono, passe `-UsuarioLocal nome`. O perfil de teste cria as tabelas e uma conta técnica fictícia na base de verificação. A modalidade `Compilar` é só local e descarta o pacote no fim. Sem `-Verificar`, o Maven empacota com `-DskipTests` e exibe um aviso. O teste de contexto é importante para detectar erros como o de CORS.

## 3. Instalação interna

```powershell
& $publicador -Acao Publicar -Verificar -Servidor $servidor
& $publicador -Acao Validar -Servidor $servidor
```

1. Revise versão, destino e recursos. Digite `Publicar` apenas quando quiser enviar à VPS. O script usa sudo de forma interativa. Não cole a chave nem senhas na linha de comando.
2. Na primeira execução, forneça o hostname sem https, caminho ou porta. Sem domínio, pressione Enter para reservar `teste.example.invalid`. O serviço fica interno. É possível demonstrar com dados fictícios por compartilhamento da tela local. Quando o domínio estiver pronto, execute `& $publicador -Acao Host -Servidor $servidor`.
3. Crie a conta de revisão, com e-mail de teste válido e senha exclusiva aleatória guardada em um gerenciador. Use 20 a 72 caracteres ASCII sem espaços e evite a sequência de cifrão e chave de abertura. As entradas são ocultas. É uma conta profissional da aplicação. A lista de identidades do Access é independente.
4. Os segredos são gerados ou recebidos na VPS, em `privado`, fora do Git. O diretório é restrito e os arquivos são gravados com modo 600 para os usuários dos serviços. A API lê `DB_PASSWORD` e os três valores de criação inicial por configtree. O banco tem sua própria senha administrativa. Nenhum segredo é variável VITE.
5. `Validar` confere a página, o endpoint CSRF, a recusa de sessão anônima, os serviços e a permissão no volume privado. Se a primeira subida falhar após a transferência, corrija a causa e use `Iniciar` para retomar a versão instalada. Não recrie volumes para contornar falhas.

O script pressupõe Docker rootful com Compose v2 recente, sudo, Bash, openssl, flock, sha256sum, curl e as imagens indicadas. A imagem do PostgreSQL em Debian usa o UID 999, a API usa 10001 e o conector 65532. Um host com mapeamento de usuários pode exigir ajuste das permissões. Os arquivos Compose referenciam a estrutura de uma versão empacotada. Evite rodar `up` diretamente na pasta de fontes.

## 4. Acesso externo restrito

1. Use um subdomínio exclusivo de teste numa zona ativa da Cloudflare. Configure primeiro a aplicação self-hosted no Access para **todo** o hostname, inclusive `/api` e downloads. Restrinja aos e-mails autorizados de Alexandre e Gabi, use MFA no provedor de identidade e retire regras públicas ou Bypass. Desative cache nesse hostname.
2. Crie um túnel nomeado exclusivo e gerenciado remotamente. Configure a rota pública do hostname para `http://web:8080`. Habilite **Protect with Access** com o identificador da aplicação. Não reutilize o conector ou o Caddy do casamento. Não abra 80, 443, 8080 ou 5432 no host. Guarde o token em privado.
3. Verifique se o hostname sem autenticação redireciona para o Access. A ação `Abrir` exige esse redirecionamento na página e em `/api/auth/csrf` antes e depois de ligar o conector. Se o Access responder com outro fluxo, como uma página 403 ou login personalizado, a checagem pode barrar a abertura. Verifique a política e adapte a checagem ao fluxo confirmado. Não retire a proteção para passar.
4. Execute o primeiro comando abaixo. Confirme o hostname protegido e digite apenas o token do túnel quando solicitado, sem o comando de instalação da Cloudflare. Em janela privada, valide que o Access aparece antes da aplicação e teste que uma conta fora da lista é recusada. Entre no CareByGabi, cadastre um paciente fictício e anexe um arquivo de teste. Confira a saída da sessão.
5. Execute `Concluir`. Ele confere se houve login, para o conector, retira os três arquivos de criação da conta e recria a API e o web. Depois execute `Abrir` novamente. Faça novo login e confirme que o paciente e o download permaneceram. A sessão anterior não precisa sobreviver ao reinício.

```powershell
& $publicador -Acao Abrir -Servidor $servidor
# Depois do login e do cadastro de teste
& $publicador -Acao Concluir -Servidor $servidor
& $publicador -Acao Abrir -Servidor $servidor
```

Confira o link pelo celular com o computador desligado, valide o acesso da Noemi e repita `Conferir` sob uso. O redirecionamento por si só não comprova a lista de autorizados nem a saúde do túnel. Compartilhe somente o endereço da revisão depois dessas verificações. A entrega da conta deve ocorrer por canal privado.

## 5. Operação e recuperação

Use `& $publicador -Acao NOME -Servidor $servidor` com uma das ações abaixo. O publicador só gerencia `carebygabi-teste`.

| Ação | Efeito |
|---|---|
| Fechar | Para somente o conector desta revisão. Em emergência, desabilite também a rota no painel |
| Parar | Para o conector e os serviços da revisão, preservando os volumes |
| Iniciar | Sobe os serviços internos. Use Abrir separadamente para o túnel parado |
| Validar | Confere os serviços internos, sem publicar uma rota |
| Publicar | Atualiza após o primeiro acesso concluído. A revisão fica indisponível durante a cópia e a troca |
| Reverter | Compara a lista e os hashes das migrations com a versão anterior, guarda cópia local e troca a aplicação se forem iguais. Não desfaz alterações em registros |

Antes de atualizar, o script interrompe as escritas, gera `banco.dump` e `anexos.tar.gz` na mesma pasta de `copias`, confere os índices dos arquivos e grava hashes. Isso usa o mesmo disco. Monitore as versões e cópias acumuladas. Se a implantação falhar depois de selecionar a nova versão, confira o estado e use `Reverter` apenas com esquema compatível. Se o banco mudou, mantenha o acesso fechado e ensaie recuperação conjunta em outra instância.

A produção tem apenas um exemplo de configuração separado e nenhum comando de ativação. Antes de uso clínico, avalie servidor separado, acesso individual, autorização, auditoria, criptografia, cópias externas automatizadas e restauração testada. Teste a restauração de um dump e dos anexos correspondentes em volumes vazios isolados, valide o histórico Flyway e compare o checksum de um download. Não copie dados reais para homologação.

### Referências técnicas

- [Cloudflare Access para aplicações próprias](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/)
- [Parâmetro token-file do cloudflared](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/run-parameters/#token-file)
- [Docker Compose e espera por saúde](https://docs.docker.com/reference/cli/docker/compose/up/)
- [Configuração externa do Spring Boot](https://docs.spring.io/spring-boot/reference/features/external-config.html)
- [Caddy e cabeçalhos do proxy](https://caddyserver.com/docs/caddyfile/directives/reverse_proxy)
