#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Plano','Conferir','Compilar','Publicar','Validar','Abrir','Concluir','Fechar','Parar','Iniciar','Reverter','Host','RepararEntrada')]
    [string]$Acao = 'Plano',
    [string]$Servidor,
    [string]$Chave = (Join-Path $HOME '.ssh/xdc_vps'),
    [switch]$Verificar,
    [switch]$MostrarDigitacao,
    [ValidatePattern('^[a-zA-Z_][a-zA-Z0-9_]{0,62}$')]
    [string]$UsuarioLocal = 'postgres'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$remoto = '/srv/aplicacoes/carebygabi-teste'
$windowsLocal = $env:OS -eq 'Windows_NT'
function Etapa-Care([string]$Texto) { Write-Host ("`n>> " + $Texto) -ForegroundColor Cyan }
function Conferir-Codigo([string]$Etapa) {
    if ($LASTEXITCODE -ne 0) { throw "$Etapa falhou (codigo $LASTEXITCODE)." }
}
function Executar-SshCare([string]$Comando) {
    & ssh -tt -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -i $Chave $Servidor $Comando
    Conferir-Codigo 'SSH'
}
function Confirmar-Care([string]$Nome) {
    Write-Host "Destino $Servidor, somente $remoto. Acao $Nome." -ForegroundColor Yellow
    if ((Read-Host "Digite $Nome para autorizar") -cne $Nome) { throw 'Cancelado antes da alteracao remota.' }
}
function Preparar-Artefatos([string]$Temp,[string]$Saida) {
    Etapa-Care 'Extraindo somente o commit atual para uma pasta temporaria'
    $fonte = Join-Path $Temp 'fonte'
    $tar = Join-Path $Temp 'fonte.tar'
    $null = New-Item -ItemType Directory -Path $fonte,$Saida,(Join-Path $Saida 'api')
    & git -C $raiz archive --format=tar -o $tar HEAD -- application backend frontend package.json package-lock.json tsconfig.json
    Conferir-Codigo 'git archive'
    & tar -xf $tar -C $fonte
    Conferir-Codigo 'tar'
    $anterior = @{}
    $vars = @('VITE_API_BASE_URL','VITE_AMBIENTE','SPRING_PROFILES_ACTIVE','SPRING_DATASOURCE_URL',
      'SPRING_DATASOURCE_USERNAME','SPRING_DATASOURCE_PASSWORD','DB_PASSWORD','CAREBYGABI_BOOTSTRAP_EMAIL',
      'CAREBYGABI_BOOTSTRAP_PASSWORD','CAREBYGABI_BOOTSTRAP_NOME','SPRING_CONFIG_IMPORT',
      'SPRING_CONFIG_LOCATION','SPRING_CONFIG_ADDITIONAL_LOCATION','SPRING_APPLICATION_JSON',
      'SPRING_FLYWAY_URL','SPRING_FLYWAY_USER','SPRING_FLYWAY_PASSWORD','CAREBYGABI_ALLOWED_ORIGINS')
    foreach ($nome in $vars) {
        $anterior[$nome] = [Environment]::GetEnvironmentVariable($nome)
        Remove-Item -LiteralPath "Env:$nome" -ErrorAction SilentlyContinue
    }
    Push-Location $fonte
    try {
        $ambientes = @(Get-ChildItem -Recurse -File -Force -Filter '.env*' | Where-Object { $_.Name -notlike '*.example' })
        if ($ambientes.Count) { throw 'Foi encontrado um arquivo de ambiente versionado. Revise o Git.' }
        Etapa-Care 'Frontend de homologacao | npm ci, lint e build'
        $env:VITE_AMBIENTE = 'homologacao'
        $npm = if ($windowsLocal) { 'npm.cmd' } else { 'npm' }
        & $npm ci --include=dev --no-audit --no-fund
        Conferir-Codigo 'npm ci'
        & $npm run conferir
        Conferir-Codigo 'estrutura, oxlint, tsc e vite'
        Etapa-Care 'Backend | Java 21'
        $argumentos = @('-B','-ntp','clean')
        if ($Verificar) {
            Write-Host 'Banco local exclusivo carebygabi_verificacao (localhost:5432). Nunca use a base da aplicacao.'
            $local = Read-Host "Senha local de $UsuarioLocal" -AsSecureString
            $env:DB_PASSWORD = [System.Net.NetworkCredential]::new('', $local).Password
            $env:SPRING_DATASOURCE_USERNAME = $UsuarioLocal
            $env:SPRING_DATASOURCE_URL = 'jdbc:postgresql://127.0.0.1:5432/carebygabi_verificacao'
            $env:SPRING_PROFILES_ACTIVE = 'prod'
            $env:CAREBYGABI_ALLOWED_ORIGINS = 'https://teste.example.invalid'
            $env:CAREBYGABI_BOOTSTRAP_EMAIL = 'teste@example.invalid'
            $env:CAREBYGABI_BOOTSTRAP_NOME = 'Teste de contexto'
            $env:CAREBYGABI_BOOTSTRAP_PASSWORD = [guid]::NewGuid().ToString('N')
            $argumentos += 'verify'
        } else {
            Write-Warning 'Empacotamento sem executar testes Maven. Use -Verificar com a base local de testes para clean verify.'
            $argumentos += @('package','-DskipTests')
        }
        Push-Location backend
        try {
            if ($windowsLocal) { & .\mvnw.cmd @argumentos } else { & sh ./mvnw @argumentos }
            Conferir-Codigo 'Maven'
        } finally { Pop-Location }
        $jars = @(Get-ChildItem 'application/backend/artefatos' -Filter '*.jar' -File)
        if ($jars.Count -ne 1) { throw 'Esperava exatamente um JAR.' }
        Copy-Item -LiteralPath $jars[0].FullName -Destination (Join-Path $Saida 'api/app.jar')
        Copy-Item 'application/docker/Dockerfile.backend' -Destination (Join-Path $Saida 'api')
        Copy-Item 'application/frontend/artefatos' -Destination (Join-Path $Saida 'site') -Recurse
        foreach ($arq in @('Compose.yaml','Caddyfile','Tunel.yaml','DuckDNS.yaml','Entrada.Caddyfile','Dockerfile.DuckDNS','Operar.sh')) {
            Copy-Item "application/vps/$arq" -Destination $Saida
        }
        $migrations = @(Get-ChildItem 'backend/start/main/resources/database/flyway/migration' -File -Recurse -Filter '*.sql' | Sort-Object FullName)
        if ($migrations.Count -lt 2) { throw 'Migrations ausentes.' }
        $lista = foreach ($m in $migrations) {
            (Get-FileHash -LiteralPath $m.FullName -Algorithm SHA256).Hash + ' ' + $m.Name
        }
        [IO.File]::WriteAllText((Join-Path $Saida 'Esquema.txt'), ($lista -join "`n")+"`n", [Text.UTF8Encoding]::new($false))
        $itens = foreach ($item in (Get-ChildItem $Saida -File -Recurse -Force)) {
            $relativo = $item.FullName.Substring($Saida.Length + 1).Replace('\','/')
            if ($relativo -notmatch '^[A-Za-z0-9._/-]+$' -or $relativo -match '(^|/)\.env|\.map$|\.pem$|\.dump$|\.key$') {
                throw "Arquivo inesperado nos artefatos: $relativo"
            }
            (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $relativo
        }
        [IO.File]::WriteAllText((Join-Path $Saida 'SHA256SUMS'), ($itens -join "`n")+"`n", [Text.UTF8Encoding]::new($false))
        Write-Host "Pacote validado localmente. $($itens.Count) arquivos mais o manifesto."
    } finally {
        Pop-Location
        foreach ($nome in $vars) {
            if ($null -eq $anterior[$nome]) { Remove-Item -LiteralPath "Env:$nome" -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($nome,$anterior[$nome]) }
        }
    }
}
if ($Acao -eq 'Plano') {
    Write-Host 'Plano local. Nenhuma conexao iniciada. Leia docs/DuckDNS.md.'
    Write-Host 'Compilar -> Conferir -> Publicar -> Validar -> Abrir -> login -> Concluir -> Abrir.'
    Write-Host 'Fechar fecha a entrada. Parar desliga apenas carebygabi-teste. Producao fora deste script.'
    return
}
if ($Acao -notin @('Compilar','Plano')) {
    if ($Servidor -notmatch '^[a-z_][a-z0-9_-]*@[a-z0-9][a-z0-9.-]*$') { throw 'Informe -Servidor usuario@host.' }
    if (-not (Test-Path -LiteralPath $Chave -PathType Leaf)) { throw 'Chave SSH ausente. Informe -Chave.' }
}
$modo = if ($MostrarDigitacao) { 'visivel' } else { 'oculto' }
if ($Acao -eq 'RepararEntrada') {
    Confirmar-Care 'RepararEntrada'
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('carefix-' + [guid]::NewGuid().ToString('N'))
    $pasta = Split-Path $tmp -Leaf
    try {
        $null = New-Item -ItemType Directory -Path $tmp
        foreach ($nome in @('Operar.sh','Dockerfile.DuckDNS','RepararEntrada.sh')) {
            $conteudo = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $nome)).Replace("`r`n","`n")
            [IO.File]::WriteAllText((Join-Path $tmp $nome),$conteudo,[Text.UTF8Encoding]::new($false))
        }
        & scp -q -r -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -i $Chave $tmp "${Servidor}:$pasta"
        Conferir-Codigo 'SCP'
        Executar-SshCare "set -e; sudo bash ./$pasta/RepararEntrada.sh; rm -rf -- ./$pasta"
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
    return
}
if ($Acao -eq 'Conferir') {
    Etapa-Care 'Consulta de recursos e projetos. Nenhum deploy'
    Executar-SshCare 'set -e; nproc; free -h; df -h / /var/lib/docker; sudo docker compose version; sudo docker compose ls -a; sudo docker ps; sudo docker stats --no-stream'
    return
}
if ($Acao -in @('Compilar','Publicar')) {
    $branch = & git -C $raiz branch --show-current
    Conferir-Codigo 'Git'
    if ($branch -cne 'desenvolvimento') { throw 'Somente a branch desenvolvimento e aceita para a revisao.' }
    $alteracoes = & git -C $raiz status --porcelain
    Conferir-Codigo 'git status'
    if ($alteracoes) { throw 'Revise e commite as alteracoes locais antes de empacotar o HEAD.' }
    $hash = & git -C $raiz rev-parse --short=12 HEAD
    Conferir-Codigo 'git rev-parse'
    $id = "$hash-" + [DateTime]::UtcNow.ToString('yyyyMMddHHmmss')
    if ($id -notmatch '^[0-9a-f]{12,40}-[0-9]{14}$') { throw 'Versao invalida.' }
    $pasta = 'carebygabi-' + [guid]::NewGuid().ToString('N')
    $temp = Join-Path ([IO.Path]::GetTempPath()) $pasta
    $saida = Join-Path $temp 'entrega'
    try {
        Preparar-Artefatos $temp $saida
        if ($Acao -eq 'Compilar') { Write-Host 'Compilacao concluida sem conectar a VPS.'; return }
        Etapa-Care 'Inventario antes de publicar'
        Executar-SshCare 'set -e; free -h; df -h /; sudo docker compose version; sudo docker stats --no-stream'
        Write-Host "Versao $id. Confira os recursos livres. Na atualizacao, o CareByGabi de teste sera interrompido para copia."
        Confirmar-Care 'Publicar'
        Etapa-Care 'Transferencia pela chave SSH existente'
        & scp -q -r -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -i $Chave $saida "${Servidor}:$pasta"
        Conferir-Codigo 'SCP'
        Executar-SshCare "set -e; sudo bash ./$pasta/Operar.sh Publicar $id $modo; rm -rf -- ./$pasta"
    } finally {
        if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
    }
    return
}
if ($Acao -ne 'Validar') { Confirmar-Care $Acao }
Executar-SshCare "sudo bash $remoto/Operar.sh $Acao - $modo"
