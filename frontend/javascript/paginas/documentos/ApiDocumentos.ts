import { requisitar } from '../compartilhado/ClienteHttp'
import type { Documento, DocumentoFormulario } from './Modelos'

export const documentosApi = {
  listar: () => requisitar<Documento[]>('/documentos'),
  criar: (form: DocumentoFormulario) => requisitar<Documento>('/documentos',
    { method: 'POST', body: JSON.stringify(form) }),
  editar: (id: string, form: DocumentoFormulario) => requisitar<Documento>(
    `/documentos/${id}`, { method: 'PUT', body: JSON.stringify(form) }),
  emitir: (id: string) => requisitar<Documento>(`/documentos/${id}/emitir`, { method: 'POST' }),
  cancelar: (id: string) => requisitar<Documento>(`/documentos/${id}/cancelar`, { method: 'POST' }),
}
