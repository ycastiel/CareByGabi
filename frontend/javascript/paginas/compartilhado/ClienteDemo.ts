import type { Credenciais } from '../pacientes/Modelos'
import { requisitar, baixar } from './ClienteHttp'

/** Assinaturas antigas preservadas para não precisar reescrever telas existentes. */
export function requisitarDemo<T>(_c: Credenciais, rota: string, init: RequestInit = {}): Promise<T> {
  return requisitar<T>(rota, init)
}
export function baixarDemo(_c: Credenciais, rota: string): Promise<Blob> { return baixar(rota) }
