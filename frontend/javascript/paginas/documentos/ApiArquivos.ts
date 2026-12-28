import { baixar, requisitar } from '../compartilhado/ClienteHttp'
import type { Anexo } from './Modelos'

export const arquivosApi = {
  listar: (pacienteId: string) => requisitar<Anexo[]>(
    `/arquivos?pacienteId=${encodeURIComponent(pacienteId)}`),
  enviar: (pacienteId: string, arquivo: File, documentoId?: string) => {
    const form = new FormData()
    form.append('pacienteId', pacienteId)
    if (documentoId) form.append('documentoId', documentoId)
    form.append('arquivo', arquivo, arquivo.name)
    return requisitar<Anexo>('/arquivos', { method: 'POST', body: form })
  },
  baixar: (id: string) => baixar(`/arquivos/${id}/download`),
}
