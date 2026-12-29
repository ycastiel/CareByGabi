# CareByGabi 8.4 | Da instalação ao primeiro cadastro

A versão 8.4 acrescenta seis arquivos de operação e dois documentos. Mantém a aplicação 8.3, com login próprio e sem segundo fator. Homologação continua em carebygabi.duckdns.org na porta 8443, operada por Publicar.ps1. Casados mantém 80 e 443. Produção usa Producao.ps1, projeto carebygabi-prod e pasta /srv/aplicacoes/carebygabi-prod. Somente a entrada HTTPS publica 9443/TCP. Banco, credenciais, cookie, rede, certificados e anexos são exclusivos. O sistema operacional, o disco e a administração Docker continuam compartilhados. Um comprometimento do host pode atingir ambos os projetos.

## 1. Integrar sem copiar por arquivo

Extraia o ZIP em Downloads/CareByGabi-8.4, fora do repositório. Use PowerShell na raiz do CareByGabi. Execute cada etapa separadamente e pare se houver erro. Confira se a árvore está limpa, a branch é desenvolvimento e a versão 8.3 está commitada. Se houver alterações, revise e preserve antes de continuar.

~~~powershell
git status --short
git branch --show-current
$patch = "$HOME\Downloads\CareByGabi-8.4\Aplicar.mjs"
node $patch
~~~

São oito ações na primeira instalação. Se o instalador apontar divergência, compare a base 8.3 local sem substituir seus ajustes. Após conferir o plano, aplique e revise.

~~~powershell
node $patch --aplicar
node $patch
$lista = Get-Content -Raw (Join-Path (Split-Path $patch) "Manifesto.json") | ConvertFrom-Json
$arquivos = @($lista.arquivo)
git add -- $arquivos
git diff --cached --stat
git diff --cached --check
~~~

A segunda consulta deve mostrar zero pendências. Confira os oito arquivos antes do commit.

~~~powershell
git commit -m "feat: preparar producao isolada e recuperacao do CareByGabi"
git push origin desenvolvimento
~~~

Revise a PR para main, inclusive as funcionalidades anteriores e as migrations. Se houver trabalho experimental em desenvolvimento, prepare uma PR seletiva com a base 8.3 validada e este patch. Só continue após integrar. Use Java 21, Node compatível com o Vite, npm, Git e OpenSSH.

~~~powershell
git switch main
git pull --ff-only origin main
git status --short
git rev-parse HEAD
git rev-parse origin/main
$prod = ".\application\vps\Producao.ps1"
$servidor = "alexandre@154.64.32.250"
& $prod -Acao Plano
& $prod -Acao Compilar
& $prod -Acao Conferir -Servidor $servidor
~~~

Os dois hashes devem coincidir. Compilar e Publicar exigem main limpa e usam o HEAD local. Compilar executa a conferência do frontend e AcessoTests. Para incluir o contexto Spring, crie uma base local descartável vazia carebygabi_verificacao em 127.0.0.1 porta 5432 e execute também `& $prod -Acao Compilar -Verificar`. Jamais use banco clínico em testes. A chave padrão é ~/.ssh/xdc_vps. Confira a identidade SSH já conhecida da VPS. Se mudar, valide pelo painel do provedor antes de prosseguir.

## 2. Preparar a infraestrutura

1. Em [DuckDNS](https://www.duckdns.org/), reserve um segundo nome disponível, por exemplo carebygabi-app.duckdns.org. Prefira uma conta separada para não compartilhar o token. Aponte o registro A para 154.64.32.250. Deixe IPv6 vazio. Mantenha o nome antigo de homologação. Este pacote está configurado para o IPv4 atual da VPS.
2. Verifique com `Resolve-DnsName carebygabi-app.duckdns.org -Type A -DnsOnly`, substituindo pelo nome escolhido. Confira no inventário se 9443 TCP está livre e se há pelo menos 2,8 GiB de memória disponível e 12 GiB de disco livre. Reserve folga adicional para ensaios, imagens e cópias temporárias. Confira a política de rede do provedor e do Docker. Não altere as portas do Casados. Restrinja 9443 ao seu IP durante o ensaio quando possível. Nunca publique Postgres ou a API diretamente.
3. Prepare um bucket S3 compatível, privado e fora desta VPS, com HTTPS, prefixo exclusivo vazio e chave restrita a esse repositório. Verifique região, custos, acesso mínimo, recuperação de versões e proteção contra exclusão usando uma conta administrativa independente. Proteja o acesso ao provedor e valide com a responsável o local de armazenamento e a retenção. O script verifica o formato do endereço. Cabe ao operador garantir independência e privacidade.
4. Se Conferir indicar falta de Restic e a VPS usar Ubuntu ou Debian, instale pelo gerenciador do host.

~~~powershell
ssh -t -i "$HOME\.ssh\xdc_vps" $servidor "sudo apt-get update && sudo apt-get install -y restic"
~~~

## 3. Subir com a entrada fechada

~~~powershell
& $prod -Acao Publicar -Servidor $servidor
& $prod -Acao Validar -Servidor $servidor
~~~

Publicar recompila, mostra o inventário e pede confirmação. Digite o hostname sem protocolo e sem porta. Informe nome e e-mail definitivos da profissional e senha exclusiva aleatória de 20 a 72 caracteres ASCII visíveis sem espaços. Evite a sequência `${`. Os campos pessoais e segredos ficam ocultos. Guarde tudo em gerenciador de senhas e entregue por canal seguro. Não publique transcrições com segredos.

O instalador gera credenciais do banco, inicia o Postgres 17, aplica as migrations e cria a primeira conta. Confirma a conta e retira os arquivos de criação inicial automaticamente. Não transfere registros de teste nem exige Concluir na produção. Se interromper, verifique o erro antes de repetir. Não apague volumes para resolver falhas.

## 4. Comprovar recuperação antes de abrir

~~~powershell
& $prod -Acao ConfigurarBackup -Servidor $servidor
& $prod -Acao Backup -Servidor $servidor
& $prod -Acao TestarRestauracao -Servidor $servidor
& $prod -Acao Agendar -Servidor $servidor
& $prod -Acao Status -Servidor $servidor
~~~

Informe `s3:https://ENDPOINT/bucket/clinica84` com o endpoint real do serviço, região, ID e segredo do S3. Guarde a senha exclusiva do Restic com pelo menos 24 caracteres fora da VPS antes de digitá-la duas vezes. Use NOVO somente em prefixo vazio. EXISTENTE reconecta um repositório já inicializado. Após qualquer troca de destino, repita Backup e TestarRestauracao. A configuração privada fica no host. Guarde também o endereço, a região, instruções para recuperar a conta, acesso ao Git e controle do DNS fora da máquina.

Backup captura o dump do banco e os anexos, depois envia o conjunto criptografado. TestarRestauracao baixa o último snapshot para uma área temporária e restaura em um PostgreSQL descartável sem rede. Confere conta, tabela de pacientes, tamanho e SHA-256 dos arquivos referenciados. Zero anexos é esperado na primeira execução. O teste não substitui dados ativos. As áreas temporárias e volumes contêm informações em claro no sistema de arquivos. Confirme proteção do disco e dos snapshots da VPS, acesso administrativo mínimo e espaço para cópias completas. Após falha abrupta, inspecione sobras privadas antes de liberar.

O systemd agenda backup diário às 02h15 e ensaio aos domingos às 04h45, horário de São Paulo. Pode haver perda de até cerca de um dia em condições normais. Ajuste a frequência antes do uso se isso for inaceitável. Status e Abrir exigem cópia de até 28 horas, teste de até 8 dias, agendamentos ativos sem falha e espaço livre. O monitoramento contínuo com alerta externo e a política de retenção precisam ser configurados à parte. Uma falha posterior não fecha o serviço automaticamente. Nenhum histórico externo é podado por este pacote.

## 5. Abrir para ensaio e decidir a liberação

~~~powershell
& $prod -Acao Abrir -Servidor $servidor
~~~

Confirme o hostname e informe o token DuckDNS da produção no terminal. Aguarde o certificado e as verificações locais. Use a URL impressa, com https e porta 9443. Fora da VPS, troque o exemplo abaixo pelo nome real.

~~~powershell
$url = "https://carebygabi-app.duckdns.org:9443"
curl.exe -sS -o NUL -w "HTTP %{http_code}\n" "$url/"
curl.exe -sS -o NUL -w "HTTP %{http_code}\n" "$url/api/pacientes"
~~~

Antes dos cadastros oficiais, registre os resultados e a aprovação da profissional.

- [ ] HTTPS confiável no celular e no computador, sem ignorar alertas. Página retorna 200 e pacientes sem sessão retorna 401. Somente login da aplicação. Confira também o Casados e a homologação.
- [ ] Confirme a conta da profissional, ausência de pacientes da homologação, revogação de sessão e logout. Tente abrir um anexo sem sessão e confirme que nenhum conteúdo é entregue.
- [ ] Com autorização da responsável, cadastre um paciente claramente fictício de validação e um PDF sintético. Verifique persistência e download. Repita Backup e TestarRestauracao e exija pelo menos um anexo conferido. Identifique e arquive o teste conforme a política acordada, inclusive nos relatórios. Nunca limpe a base inteira.
- [ ] Confirme o primeiro disparo automático, monitore falhas de backup, validade do certificado, indisponibilidade e disco. Formalize responsáveis e teste a recuperação fora do host. Revise registros de acesso, permissões, proteção dos dispositivos e o risco de login sem segundo fator.
- [ ] Se algum ponto falhar, use Fechar e corrija antes de aceitar dados clínicos. O ensaio automatizado não comprova sozinho recuperação integral da VPS.

## 6. Operação

Execute as ações individualmente com `& $prod -Acao NOME -Servidor $servidor`.

| Ação | Efeito |
|---|---|
| Fechar | Interrompe a entrada pública da produção. |
| Parar | Fecha a entrada e para os serviços internos. Os timers continuam agendados e podem falhar. |
| Iniciar | Sobe serviços internos. Rode Validar e confira Status antes de Abrir. |
| RecuperarSenha | Recuperação administrativa da conta única. Use uma nova senha aleatória de 20 a 64 letras e números e valide as sessões depois. |
| Reverter | Volta à versão anterior compatível, preservando dados. Valide antes de reabrir. |
| Publicar | Nas atualizações, exige prontidão, interrompe o acesso e testa uma cópia antes da troca. Reserve janela de manutenção. Mudanças de migrations exigem plano separado. |

Se uma atualização falhar, confira a versão ativa e mantenha a entrada fechada. Em caso de perda de dados, suspenda escritas, preserve os volumes e snapshots, selecione uma cópia anterior ao incidente e restaure em infraestrutura isolada. Recrie o papel care e a base, restaure banco.dump com pg_restore sem proprietários e ACL antigos, recupere anexos para o volume de testes com proprietário 10001, valide integridade, versão do código e acesso. Só promova após revisão e rotação das credenciais. Não há restauração destrutiva automatizada. O backup não inclui DNS, chaves de administração, imagens ou segredos da VPS.

### Referências

[Restic e S3](https://restic.readthedocs.io/en/stable/030_preparing_a_new_repo.html) · [Restauração](https://restic.readthedocs.io/en/stable/050_restore.html) · [Rede e firewall Docker](https://docs.docker.com/engine/network/packet-filtering-firewalls/) · [pg_dump](https://www.postgresql.org/docs/17/app-pgdump.html)
