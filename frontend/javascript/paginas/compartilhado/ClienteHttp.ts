/** Cliente único: sessão HttpOnly, CSRF e nenhum Basic Auth/JWT no armazenamento do navegador. */
export class ErroApi extends Error {
  readonly status: number
  constructor(status: number, mensagem: string) {
    super(mensagem)
    this.name = 'ErroApi'
    this.status = status
  }
}
export interface Perfil { id: string; nome: string; email: string }
export const sessaoEncerrada = 'carebygabi:sessao-encerrada'
const base = (import.meta.env.VITE_API_BASE_URL || '').replace(/\/$/, '')
let tokenCsrf: string | null = null
const endereco = (rota: string) => `${base}/api${rota}`

async function lerErro(resposta: Response): Promise<never> {
  if (resposta.status === 401 || resposta.status === 403) {
    tokenCsrf = null
    if (!resposta.url.endsWith('/auth/login')) window.dispatchEvent(new Event(sessaoEncerrada))
  }
  const body: unknown = await resposta.json().catch(() => null)
  const mensagem = body && typeof body === 'object' && 'mensagem' in body && typeof body.mensagem === 'string'
    ? body.mensagem : `Falha HTTP ${resposta.status}`
  throw new ErroApi(resposta.status, mensagem)
}

export async function atualizarCsrf(): Promise<void> {
  const resposta = await fetch(endereco('/auth/csrf'), { credentials: 'include', cache: 'no-store' })
  if (!resposta.ok) return lerErro(resposta)
  const body = await resposta.json() as { token: string }
  tokenCsrf = body.token
}

export async function requisitar<T>(rota: string, opcoes: RequestInit = {}): Promise<T> {
  const metodo = (opcoes.method ?? 'GET').toUpperCase()
  const mutacao = !['GET', 'HEAD', 'OPTIONS'].includes(metodo)
  if (mutacao && !tokenCsrf) await atualizarCsrf()
  const headers = new Headers(opcoes.headers)
  headers.set('Accept', 'application/json')
  if (opcoes.body && !(opcoes.body instanceof FormData)) headers.set('Content-Type', 'application/json')
  if (mutacao && tokenCsrf) headers.set('X-CSRF-TOKEN', tokenCsrf)
  let resposta: Response
  try {
    resposta = await fetch(endereco(rota), { ...opcoes, credentials: 'include', headers, cache: 'no-store' })
  } catch { throw new ErroApi(0, 'Não foi possível conectar à API.') }
  if (!resposta.ok) {
    // Após timeout da sessão, não repetir uma operação que poderia ter sido gravada.
    return lerErro(resposta)
  }
  if (resposta.status === 204 || resposta.status === 205) return undefined as T
  return resposta.json() as Promise<T>
}

export async function baixar(rota: string): Promise<Blob> {
  let resposta: Response
  try { resposta = await fetch(endereco(rota), { credentials: 'include', cache: 'no-store' }) }
  catch { throw new ErroApi(0, 'Falha de conexão durante o download.') }
  if (!resposta.ok) return lerErro(resposta)
  return resposta.blob()
}

export const authApi = {
  entrar: async (email: string, senha: string) => {
    await atualizarCsrf()
    const perfil = await requisitar<Perfil>(
      '/auth/login', { method: 'POST', body: JSON.stringify({ email, senha }) })
    tokenCsrf = null
    await atualizarCsrf()
    return perfil
  },
  verificar: () => requisitar<Perfil>('/auth/me'),
  sair: async () => { await requisitar<void>('/auth/logout', { method: 'POST' }); tokenCsrf = null },
  trocarSenha: async (atual: string, nova: string) => {
    await requisitar<void>('/auth/senha', { method: 'POST', body: JSON.stringify({ atual, nova }) })
    tokenCsrf = null
  },
}
