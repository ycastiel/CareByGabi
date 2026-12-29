# CareByGabi 8.2 • Homologação com DuckDNS

Este guia substitui os passos de acesso externo de Homologacao.md para carebygabi.duckdns.org. O alvo é exclusivamente carebygabi-teste. O banco, os anexos e o volume TLS são próprios. Nenhum comando deve recriar o Caddy do casamento. Não use pacientes, documentos ou senhas reais de produção.

## 1. Instalação local sobre 8.1

Extraia fora do repositório. No PowerShell aberto na raiz do CareByGabi, confirme a branch desenvolvimento e a ausência de alterações alheias ao patch. Execute uma linha por vez. Pare em caso de erro ou conflito.

```powershell
git branch --show-current
git status --short
$patch = "$HOME\Downloads\CareByGabi-8.2-DuckDNS\Aplicar.mjs"
node $patch
node $patch --aplicar
node $patch
git status --short
git diff
```

O instalador espera oito arquivos na primeira execução e zero ações na última. Confira os novos também. Se já tiver aplicado parte, a contagem pode ser menor.

```powershell
git add -- application/vps/Caddyfile application/vps/Compose.yaml application/vps/Dockerfile.DuckDNS application/vps/DuckDNS.yaml application/vps/Entrada.Caddyfile application/vps/Operar.sh application/vps/Publicar.ps1 docs/DuckDNS.md
git diff --cached --stat
git commit -m "Configura HTTPS com DuckDNS na homologacao do CareByGabi"
$publicador = ".\application\vps\Publicar.ps1"
& $publicador -Acao Compilar
```

Espere BUILD SUCCESS e 14 arquivos mais manifesto. Para rodar os testes Maven, acrescente -Verificar a Compilar ou Publicar com o banco local descartável carebygabi_verificacao previamente preparado conforme Homologacao.md. A compilação padrão executa lint e build do frontend e empacota o backend sem executar os testes Java.

## 2. Conferência e publicação interna

```powershell
Resolve-DnsName carebygabi.duckdns.org -Type A -DnsOnly
$servidor = "alexandre@154.64.32.250"
& $publicador -Acao Conferir -Servidor $servidor
& $publicador -Acao Publicar -Servidor $servidor
```

Confira se o DNS retorna somente 154.64.32.250. Mantenha o IPv6 vazio. Verifique antes da confirmação que o destino é /srv/aplicacoes/carebygabi-teste. Confira o Casados antes e depois. Publicar refaz o pacote do commit e só envia após confirmação. O acesso SSH usa a chave já conhecida. Sudo pede a senha da VPS. No primeiro deploy, aceite o hostname padrão pressionando Enter. Informe e-mail e senha exclusivos para o login do aplicativo, com 20 a 72 caracteres ASCII sem espaços. Use um gerenciador de senhas. Se selecionou um host incorreto, use a ação Host e informe carebygabi.duckdns.org sem porta, protocolo ou barra.

```powershell
& $publicador -Acao Validar -Servidor $servidor
```

Somente continue após as verificações internas. A origem do Spring deve incluir https://carebygabi.duckdns.org:8443. A interface e a API usam a mesma origem. O acesso ao banco permanece interno.

## 3. Abrir o HTTPS

Abrir publica a porta TCP 8443 no IPv4 informado. Confira antes as regras do provedor e do Docker, pois a publicação Docker pode contornar o UFW. Restrinja as origens de rede se possível. Não abra 5432 ou 8080 e não altere 80 ou 443. O Docker precisa de saída para baixar dependências. A borda precisa de HTTPS para ACME e DuckDNS e DNS para os resolvedores configurados.

```powershell
& $publicador -Acao Abrir -Servidor $servidor
```

Confirme Abrir e repita carebygabi.duckdns.org. A primeira compilação do Caddy com o módulo DuckDNS pode demorar vários minutos. Aguarde. Informe o token do painel DuckDNS somente no prompt oculto. Escolha uma segunda senha aleatória de 20 a 64 letras e números para o usuário externo revisao. Guarde as duas senhas separadamente. A senha externa fica armazenada como hash bcrypt. O token precisa continuar disponível na VPS para renovação, em arquivo privado montado apenas na borda. Não cole o token em comandos, Git, capturas, logs ou mensagens.

O Caddy usa o desafio DNS-01 para emitir o certificado e guarda o material TLS em volume persistente. A renovação automática requer a entrada em execução e o token válido. O publicador espera HTTPS válido e 401 sem credenciais em três rotas. Se a verificação falhar, ele tenta parar a entrada. Em caso de desconexão ou dúvida, use Fechar e confira de fora. Não repita a emissão em sequência. Confira DNS, token, disponibilidade da porta e conectividade antes de tentar outra vez.

## 4. Testar e retirar as credenciais de inicialização

Do Windows, sem informar senha e sem ignorar avisos de certificado, espere três respostas 401.

```powershell
foreach ($rota in @("/", "/api/auth/csrf", "/api/pacientes")) {
    curl.exe -sS -o NUL -w "%{http_code}" "https://carebygabi.duckdns.org:8443$rota"
    Write-Host " $rota"
}
```

Em uma janela privada, abra https://carebygabi.duckdns.org:8443/ e confira o certificado. Entre primeiro com revisao e a senha externa. Em seguida, use o e-mail e a senha da aplicação. Teste um registro fictício e saia. A autenticação do navegador pode ficar em cache mesmo após sair do aplicativo. Feche todas as janelas privadas ao terminar.

Após um login bem-sucedido, execute separadamente

```powershell
& $publicador -Acao Concluir -Servidor $servidor
& $publicador -Acao Abrir -Servidor $servidor
```

Concluir interrompe a entrada e remove os segredos de inicialização, preservando a conta no banco. Ao reabrir, Enter mantém token e senha externa. TROCAR substitui ambos. Teste novo login e persistência pelo Wi-Fi e pela rede móvel. Não compartilhe o token DuckDNS com a Gabi. Envie credenciais por canal seguro separado. A barreira externa é compartilhada e não equivale a MFA.

## 5. Encerrar e atualizar

```powershell
& $publicador -Acao Fechar -Servidor $servidor
```

Fechar interrompe a borda. Parar também interrompe os serviços internos. Iniciar liga os serviços internos. Use Validar e depois Abrir para voltar. Em atualizações, confirme o commit, execute Publicar, Validar e Abrir. Reverter depende de versão anterior compatível e migrations iguais. Não desfaz mudanças no banco. A cópia local na VPS não substitui backup externo.

Antes de qualquer uso clínico, separe produção, revise acesso individual, MFA, tentativas de login, logs, disponibilidade, proteção dos anexos e backups externos com restauração testada. A senha adicional não protege contra todos os riscos da hospedagem compartilhada.
