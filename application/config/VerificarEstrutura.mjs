// Checagem leve para o layout atual. Para módulos resolvidos dinamicamente, confira os avisos.
import { readdirSync, readFileSync } from 'node:fs'
import { posix as path } from 'node:path'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('../..', import.meta.url)))
const componentes = new Set()
const distintos = new Map()
const vistos = new Set()
const erros = []
const entradas = ['application/frontend/start', 'frontend']
let java = 0
function visitar(pasta) {
  for (const item of readdirSync(pasta, { withFileTypes: true })) {
    if (['artefatos', 'node_modules', 'target', 'dist', '.git'].includes(item.name)) continue
    const nome = path.join(pasta, item.name)
    const chave = nome.toLowerCase()
    if (distintos.has(chave)) erros.push('Colisão de caixa: ' + nome + ' e ' + distintos.get(chave))
    distintos.set(chave, nome)
    if (item.isDirectory()) { visitar(nome); continue }
    if (/\.(?:tsx?|java|css)$/.test(nome) && !/\.d\.ts$/.test(nome) && nome !== 'frontend/css/global.css'
        && !/^[A-Z][A-Za-z0-9]*\./.test(item.name)) erros.push('Revise o PascalCase em ' + nome)
    if (nome.endsWith('.java')) java++
    if (/\.(?:tsx?|css|png|webp|svg|jpe?g)$/.test(nome) && !/\.d\.ts$/.test(nome)) componentes.add(nome)
  }
}
for (const pasta of [...entradas, 'backend/start', 'application/backend/start']) visitar(pasta)
function acompanhar(nome) {
  if (vistos.has(nome)) return
  vistos.add(nome)
  if (!/\.(?:tsx?|css)$/.test(nome)) return
  const codigo = readFileSync(nome, 'utf8')
  const imports = /(?:\bfrom\s*|\bimport\s*\(?\s*|@import\s+|url\(\s*)['"](\.[^'"]+)['"]/g
  for (const [, alvo] of codigo.matchAll(imports)) {
    const base = path.join(path.dirname(nome), alvo.split('?')[0])
    const opcoes = [base, base + '.ts', base + '.tsx', base + '/index.ts', base + '/index.tsx']
    const achado = opcoes.find(c => componentes.has(c))
    if (!achado) erros.push('Caminho ou capitalização incorreta em ' + nome + ' → ' + alvo)
    else acompanhar(achado)
  }
}
const inicio = 'application/frontend/start/Main.tsx'
if (componentes.has(inicio)) acompanhar(inicio)
else erros.push('Entrada ausente ' + inicio)
for (const caminho of componentes) {
  if (!vistos.has(caminho)) console.warn('Sem referência estática a partir de Main.tsx. Confira ' + caminho)
}
console.log(`${vistos.size}/${componentes.size} arquivos do frontend alcançados. ${java} nomes Java conferidos.`)
if (erros.length) {
  for (const erro of erros) console.error(erro)
  process.exitCode = 1
}
