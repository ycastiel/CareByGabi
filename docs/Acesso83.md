# CareByGabi 8.3 • Acesso em homologação

Estas instruções substituem o fluxo de senha externa dos guias anteriores. A página do React, seus recursos e a obtenção de CSRF passam a ser públicos. O Spring valida a sessão nas rotas clínicas. O Caddy descarta Authorization e informa o endereço observado na conexão direta. O modelo pressupõe uma instância Java e os dois proxies do pacote. A revisão é exclusiva para dados fictícios.

## 1. Instalar sobre a 8.2.2

Extraia em Downloads, fora do repositório. Execute uma linha de cada vez, na raiz do projeto. Confirme desenvolvimento e uma árvore limpa. Se a consulta inicial indicar mudanças, preserve-as antes de prosseguir. Se aparecer conflito, pare e compare os arquivos indicados.

```powershell
git branch --show-current
git status --short
$patch = "$HOME\Downloads\CareByGabi-8.3\Aplicar.mjs"
node $patch
node $patch --aplicar
node $patch
git status --short
npm run conferir
```

A última consulta deve indicar zero ações. Depois de conferir os arquivos, selecione somente os do pacote.

```powershell
$lista = Get-Content -Raw (Join-Path (Split-Path $patch) "Manifesto.json") | ConvertFrom-Json
$arquivos = @($lista.arquivo)
git add -- $arquivos
git diff --cached --stat
git commit -m "feat: centraliza login e gerencia sessoes do CareByGabi"
```

## 2. Atualizar a VPS antes do primeiro login

O publicador envia o commit e requer a árvore limpa. Não reinstale os reparos antigos. Não use Concluir antecipadamente. A atualização antes do primeiro login verifica host, presença do e-mail inicial, uma conta ativa e igualdade dos manifestos de migrations. Se a comparação falhar, confira a origem da diferença antes de alterar os arquivos. Não há nova migration.

```powershell
$publicador = ".\application\vps\Publicar.ps1"
$servidor = "alexandre@154.64.32.250"
& $publicador -Acao Conferir -Servidor $servidor
& $publicador -Acao Publicar -Servidor $servidor
& $publicador -Acao Validar -Servidor $servidor
& $publicador -Acao Abrir -Servidor $servidor
```

Pare se qualquer comando falhar. Confirme Publicar somente para carebygabi-teste. Haverá breve interrupção. O script fecha a entrada, para web e API, copia banco e anexos na própria VPS e sobe a versão nova. O pacote padrão compila sem executar testes Java. Acrescente -Verificar a Publicar somente com carebygabi_verificacao local descartável conforme Homologacao.md.

Em Abrir, digite carebygabi.duckdns.org e pressione Enter para conservar o token. Não use a senha de revisao. O hash externo antigo permanece no diretório privado para eventual reversão. A entrada nova monta só o token. O teste da VPS exige TLS válido, 200 para a página e CSRF, 401 para perfil, pacientes e sessões, sem WWW-Authenticate. Se detectar falha, tenta fechar a entrada.

## 3. Verificar de fora da VPS

Em uma janela privada nova, abra https://carebygabi.duckdns.org:8443/ e use o e-mail e a senha da aplicação. Não aceite certificado inválido. Para conferir sem enviar credenciais e sem imprimir cookies,

```powershell
foreach ($rota in @("/", "/api/auth/csrf", "/api/auth/me", "/api/pacientes", "/api/auth/sessoes")) {
    Write-Host $rota
    curl.exe -sS -D - -o NUL "https://carebygabi.duckdns.org:8443$rota" | Select-String '^(HTTP/|WWW-Authenticate:)'
}
```

Espere 200, 200, 401, 401 e 401, sem desafio Basic. Se aparecer um desafio, página clínica aberta ou certificado incorreto, feche a entrada com Fechar. Não envie dados de pacientes ou segredos nos logs.

Após o primeiro login bem-sucedido, salve o trabalho e rode uma linha por vez.

```powershell
& $publicador -Acao Concluir -Servidor $servidor
& $publicador -Acao Abrir -Servidor $servidor
```

Concluir confere o registro de sucesso e remove os arquivos de credenciais iniciais. O backend reinicia e as sessões expiram. Se a inicialização já foi concluída anteriormente, pule essa etapa.

## 4. Recuperação administrativa

Use apenas se a senha do aplicativo tiver sido perdida. Confirme a identidade da profissional em canal combinado antes de redefinir. Sem endpoint público, sem envio de senha por e-mail. A ação requer o operador 8.3 na VPS, acesso administrativo e exatamente uma conta ativa.

```powershell
& $publicador -Acao RecuperarSenha -Servidor $servidor
```

Confirme a ação e o e-mail cadastrado. Gere 20 a 64 letras e números aleatórios em um gerenciador. A senha vai pela entrada padrão para BCrypt. A ação fecha o acesso, para o backend, atualiza a conta e a auditoria em uma transação, reinicia os serviços internos e encerra as sessões. Aguarde a confirmação antes de abrir novamente. Em caso de falha após a parada, confira se a transação foi concluída e use Iniciar e Validar antes de Abrir. Não repita redefinições às cegas.

```powershell
& $publicador -Acao Abrir -Servidor $servidor
```

Se ainda houver bootstrap, faça login e conclua a seção 3. O parâmetro -MostrarDigitacao continua disponível, mas exibe o que for digitado no terminal. Prefira a opção padrão para a redefinição.

## 5. Sessões, limites e auditoria

Em dois navegadores, abra Sessões ativas no menu e encerre o outro. A próxima consulta protegida nesse navegador deve falhar. Conteúdo já exibido pode ficar visível até nova requisição. O nome do dispositivo é aproximado. A lista usa identificadores próprios, sem revelar cookies.

O limite por instância considera cinco falhas por e-mail e 25 por origem em uma janela de 15 minutos. Uma tentativa bem-sucedida limpa a contagem do e-mail. Há reserva antes da comparação para limitar chamadas simultâneas. A sexta tentativa da conta recebe 429. O primeiro bloqueio e as falhas de autenticação são registrados, sem registrar a senha ou o e-mail digitado. A limitação é temporária, tem capacidade limitada e reinicia com o backend. Não é uma defesa completa contra tráfego distribuído.

No PostgreSQL de homologação, a consulta abaixo mostra os eventos sem expor segredos.

```sql
SELECT acao, sucesso, criado_em
FROM logs_auditoria
WHERE acao IN ('LOGIN_SUCESSO','LOGIN_FALHA','LOGIN_BLOQUEADO','LOGOUT',
               'SESSAO_REVOGADA','OUTRAS_SESSOES_REVOGADAS','SENHA_REDEFINIDA_ADMIN')
ORDER BY criado_em DESC LIMIT 20;
```

Fechar retira o acesso HTTPS. Reverter exige a imagem anterior e migrations idênticas, cria uma cópia e retorna à versão anterior com a entrada fechada. Voltar à 8.2.2 restaura também a exigência de autenticação externa. Não use exclusão de volumes.
