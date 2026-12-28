# CareByGabi • frontend

Execute `npm ci` e `npm run dev` na raiz. O Vite abre em `http://127.0.0.1:5173` e encaminha `/api` para o Spring local. Use o perfil `dev` com sessão e mantenha `VITE_API_BASE_URL` vazio para essa origem. O perfil `demo` antigo é incompatível com esse login.

- A entrada está em `application/frontend/start`. Os arquivos de configuração ficam em `application/config`.
- Em `frontend/javascript/paginas`, cada domínio define seu `Modelos.ts` e seus clientes `Api*.ts`. O cliente HTTP de sessão e os tipos usados no painel estão em `compartilhado`.
- As telas ficam em `frontend/paginas`. As cores vêm de `frontend/css/global.css`. Classes usadas por vários módulos ficam em `frontend/css/componentes/Modulos.css`.
- Mantenha PascalCase no código, minúsculas nas pastas e os nomes de configuração esperados pelas ferramentas. O logotipo é importado pelo componente e processado pelo Vite.

Para checar o projeto, rode `npm run conferir` na raiz. O build sai em `application/frontend/artefatos`. Consulte [o guia de homologação](../docs/Homologacao.md) antes de publicar.
