import type { Servico, ServicoFormulario } from './Modelos'
import { requisitar } from '../compartilhado/ClienteHttp'

export const servicosApi = {
  listar: () => requisitar<Servico[]>('/servicos'),
  criar: (dados: ServicoFormulario) => requisitar<Servico>('/servicos', { method: 'POST', body: JSON.stringify(dados) }),
  atualizar: (id: string, dados: ServicoFormulario) => requisitar<Servico>(`/servicos/${id}`, { method: 'PUT', body: JSON.stringify(dados) }),
}
