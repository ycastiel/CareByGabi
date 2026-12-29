import { requisitar } from '../compartilhado/ClienteHttp'
import type { Cobranca, CobrancaFormulario, Pagamento, PagamentoFormulario } from './Modelos'

export const financeiroApi = {
  listarCobrancas: () => requisitar<Cobranca[]>('/financeiro/cobrancas'),
  criarCobranca: (form: CobrancaFormulario) =>
    requisitar<Cobranca>('/financeiro/cobrancas', { method: 'POST', body: JSON.stringify(form) }),
  editarCobranca: (id: string, form: CobrancaFormulario) =>
    requisitar<Cobranca>(`/financeiro/cobrancas/${id}`, { method: 'PUT', body: JSON.stringify(form) }),
  cancelarCobranca: (id: string) =>
    requisitar<Cobranca>(`/financeiro/cobrancas/${id}/cancelar`, { method: 'POST' }),
  listarPagamentos: (id: string) =>
    requisitar<Pagamento[]>(`/financeiro/cobrancas/${id}/pagamentos`),
  pagar: (id: string, form: PagamentoFormulario) =>
    requisitar<Pagamento>(`/financeiro/cobrancas/${id}/pagamentos`,
      { method: 'POST', body: JSON.stringify(form) }),
}
