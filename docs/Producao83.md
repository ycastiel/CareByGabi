# Produção • Ensaio e critérios de abertura

Podemos iniciar a preparação agora. O servidor de teste usa o perfil Spring prod para simular HTTPS. Isso não o torna apto a receber prontuários reais. A versão 8.3 não publica em produção.

## Ensaio local da main

Após validar a 8.3, revisar e integrar o código na main, rode com a main limpa. Não execute o merge apenas para testar esta instrução. O comando compila o código da main em uma pasta temporária, com a interface de produção. Não usa SSH, não envia arquivos e remove a pasta ao final.

```powershell
& .\application\vps\Publicar.ps1 -Acao EnsaioProducao
```

Para incluir testes Maven, acrescente -Verificar com PostgreSQL local descartável carebygabi_verificacao. O ensaio não valida DNS, certificados ou recuperação da produção.

## Sequência sugerida

1. Homologar no computador e celular. Conferir login, troca de dispositivo, revogação, recuperação administrativa, saída e bloqueio de acesso anônimo. Remover o bootstrap com Concluir.
2. Reservar um host exclusivo sob controle da profissional e uma infraestrutura isolada. Preferência por outra VPS para limitar o impacto de falhas ou acesso administrativo compartilhado com o casamento. Se optar pela atual, rever memória, disco e isolamento após medir carga. Manter 80 e 443 do Casados intactas. Usar nome de host distinto da homologação para evitar compartilhamento de cookies.
3. Criar o projeto independente carebygabi, com diretório /srv/aplicacoes/carebygabi, imagens do commit aprovado, banco vazio, usuário sem privilégios administrativos, segredos novos, certificados e volumes exclusivos. Não copiar a base de teste. Preparar acesso do administrador, recuperação e auditoria com a profissional. Omitir -MostrarDigitacao. Não reutilizar o publicador de homologação trocando nomes.
4. Antes da abertura, limitar taxa também na borda, revisar expiração de sessões, permissões sobre prontuários, verificação de anexos, logs e retenção. Configurar monitoramento de disco, memória, falhas de login, renovação TLS e execução dos backups. Sem MFA no aplicativo nesta entrega, recomendar acesso privado ou outro controle complementar para dados clínicos.
5. Definir perda de dados e tempo de indisponibilidade toleráveis com a profissional. Como ponto inicial, cópia diária consistente do PostgreSQL e anexos fora da VPS, cifrada, com credenciais separadas, retenção definida e alertas. Uma cópia por dia pode perder até um dia de trabalho. Encurtar o intervalo se isso for inaceitável.
6. Restaurar em ambiente isolado a partir da cópia externa. Validar registros fictícios, abertura dos anexos e login. Documentar data, duração, resultado e responsável. Ensaiar reversão e eliminar os dados fictícios antes de iniciar um banco definitivo limpo.
7. Somente após as verificações técnicas e a liberação da profissional, autorizar os cadastros reais. Não habilitar importação ou transcrição por IA nesta etapa.
