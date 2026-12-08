# Ezato

Registro de despesas pessoais por voz. Você fala uma frase, o app entende, organiza e guarda —
sem formulário, sem integração bancária e sem depender de internet.

> "ontem gastei 150 de gasolina no crédito do Nubank e hoje 85 no mercado pelo Pix do Inter"

Vira duas despesas, com valor, data, categoria, banco, forma de pagamento e fatura preenchidos,
prontas para conferência. Cada uma gera uma mensagem formatada para compartilhar em qualquer app.

PWA de arquivo único, em JavaScript puro. **Nenhuma dependência externa** — nada de framework, CDN
ou fonte remota. Abre offline, instala no celular e funciona sem servidor.

## Recursos

- **Registro por voz** (Web Speech API) ou texto, com ditado do teclado como alternativa
- **Interpretação local** de valor, data, pagamento, banco, parcelas e fatura — opcionalmente por IA
- **Fatura do cartão** como campo próprio, independente da forma de pagamento
- **Histórico** com filtros por período, banco, categoria, pagamento, fatura e status
- **Mensagem pronta** para copiar ou compartilhar pelo menu nativo, individual ou em lote
- **Relatório do período** em JSON (com totais agrupados) e CSV
- **Backup e restauração** em JSON, somativo e sem perder registros
- **Sincronização opcional** por Supabase, com login por código no e-mail
- Funciona **offline**, inclusive depois de instalado

## Rodando localmente

Não há build. Qualquer servidor estático serve:

```bash
python3 -m http.server 8000
# abra http://localhost:8000
```

Abrir o `index.html` direto pelo sistema de arquivos (`file://`) não funciona: service worker e
microfone exigem origem servida.

## Publicando

Precisa de **HTTPS** — sem isso o microfone e a instalação não liberam. Todos os caminhos são
relativos, então funciona em subpasta sem ajuste.

| Onde | Como |
|---|---|
| **GitHub Pages** | Suba os arquivos na raiz → Settings → Pages → branch `main`, pasta `/ (root)` |
| **Vercel** | `vercel.com/drop` aceita o zip pelo navegador; entre na conta para o site não expirar |
| **Netlify** | Arraste a pasta ou o zip em `app.netlify.com/drop` |

> **Atenção:** os dados pertencem ao endereço. Trocar a URL do deploy zera o histórico, porque o
> IndexedDB pertence àquela origem. Fixe o endereço definitivo antes de lançar gastos de verdade,
> ou exporte o JSON antes de migrar.

## Instalando no celular

- **Android / Chrome:** menu ⋮ → *Instalar aplicativo*. O app também oferece um botão próprio em
  Ajustes → Preferências quando o navegador permite.
- **iPhone / Safari:** botão Compartilhar → *Adicionar à Tela de Início*. Pelo Chrome do iPhone a
  opção não existe.

Instalado, abre em tela cheia, sem barra de navegador, e funciona offline.

## Configuração

### Interpretação

Três modos em **Ajustes → Interpretação**, escolhidos por quem usa:

| Modo | Onde roda | Custo |
|---|---|---|
| **Leitura local** (padrão) | no aparelho, offline | nenhum |
| **IA com minha chave** | API da Anthropic, direto do navegador | de quem colou a chave |
| **Endpoint próprio** | serviço seu (n8n, serverless) | de quem mantém o serviço |

No modo da chave, a requisição sai do próprio navegador com o cabeçalho
`anthropic-dangerous-direct-browser-access: true`, exigido pela Anthropic para liberar CORS. A chave
fica no IndexedDB do aparelho e não passa por servidor nenhum do projeto. É o padrão "traga sua
própria chave": quem tem o aparelho consegue lê-la no devtools, o que é aceitável por ser a chave do
próprio dono — e inaceitável para uma chave do projeto distribuída no app.

**Em qualquer modo a leitura local é a rede de segurança.** Se a IA falhar, recusar a chave, demorar
ou o aparelho estiver offline, o app interpreta localmente, salva e avisa — nunca trava o registro.

O que a leitura local entende:

| O quê | Exemplos |
|---|---|
| Valor | `150`, `R$ 1.250,90`, `cento e cinquenta reais`, `dois mil` |
| Data | `hoje`, `ontem`, `anteontem`, `sexta passada`, `dia 3`, `03/12` |
| Pagamento | pix, crédito, débito, dinheiro, boleto, transferência |
| Banco | nomes e apelidos cadastrados em Ajustes → Bancos |
| Parcelas | `3x`, `em 3 vezes`, `parcelado em 4` |
| Fatura | `próxima fatura`, `joguei pra próxima`, `fatura de janeiro` |
| Vários gastos | separados por "e", vírgula ou ponto e vírgula |

Trechos seguintes da mesma frase herdam data, banco e pagamento do anterior quando não os repetem.
Nada é inventado: o que não foi dito vai marcado para a revisão.

### Contrato do endpoint

`POST` com JSON:

```json
{
  "text": "ontem gastei 150 de gasolina no crédito do Nubank",
  "today": "2026-12-07",
  "timezone": "America/Fortaleza",
  "banks": [{ "name": "Nubank", "aliases": ["roxinho"] }],
  "categories": ["Alimentação", "Transporte", "..."],
  "payments": ["Pix", "Cartão de crédito", "..."],
  "defaultBank": null
}
```

Resposta esperada:

```json
{
  "expenses": [
    {
      "amount": 150,
      "description": "gasolina",
      "category": "Transporte",
      "date": "2026-12-06",
      "bank": "Nubank",
      "payment": "Cartão de crédito",
      "invoice": "2027-01",
      "merchant": null,
      "installments": null,
      "notes": null,
      "missing": []
    }
  ]
}
```

`amount` em reais. `invoice` é a fatura em `AAAA-MM` e vale mesmo quando o pagamento é outro — um Pix
lançado no crédito, por exemplo. `missing` lista o que o endpoint não determinou. O formato
`{"output": {"expenses": [...]}}`, padrão de saída do n8n, também é aceito. O campo Token vai no
cabeçalho `Authorization: Bearer <token>`.

### Sincronização (Supabase)

Opcional. Sem ela o app funciona igual, só não sai do aparelho.

1. Crie um projeto no Supabase.
2. Aplique `supabase/001_ezato.sql` — cria `expenses`, `banks`, `categories`, índices, RLS por
   usuário e os triggers de `updated_at`.
   Depois aplique `supabase/002_synced_at.sql` — carimbo do servidor que a sincronização usa como
   cursor. Sem ela o app continua funcionando, mas uma edição feita offline num aparelho pode não
   chegar a outro que sincronizou depois do horário dela.
3. Preencha `SB.url` e `SB.key` no topo do bloco de sincronização em `index.html`, com a URL do
   projeto e a chave publicável.

O login é por código de seis dígitos no e-mail, sem senha. A sincronização envia o que está pendente,
puxa o que mudou desde o último carimbo do servidor (`synced_at`, um cursor por tabela, em páginas
de 1000) e resolve conflito pelo `updatedAt` mais recente. Sair da conta zera os cursores. Dispara ao
abrir, 2,5 s depois de cada alteração, quando a rede volta e no botão manual. Exclusões viajam por
lápide, então apagar num aparelho apaga no outro.

A chave publicável é pública por natureza: o RLS é que protege, liberando apenas as linhas do próprio
usuário. Sem login, as tabelas não devolvem nada.

## Estrutura

```
index.html              o app inteiro: estilos, interface, interpretação, armazenamento, sync
manifest.webmanifest    nome, ícones, cores e modo standalone
sw.js                   service worker — cache do app para funcionar offline
icons/                  192, 512, maskable, apple-touch e favicon
supabase/001_ezato.sql  migração das tabelas, índices e políticas RLS
supabase/002_synced_at.sql  carimbo do servidor usado como cursor da sincronização
```

Ao publicar uma versão nova, troque o número do cache na primeira linha do `sw.js`
(`ezato-v4` → `v5`). Sem isso os aparelhos continuam abrindo a versão guardada.

## Dados

Ficam no **IndexedDB** do aparelho, com queda para localStorage e, no pior caso, memória da sessão —
o modo ativo aparece em Ajustes → Preferências. Na abertura o app pede `navigator.storage.persist()`
para escapar da limpeza automática por inatividade.

Valores são inteiros em centavos. Datas de despesa em `AAAA-MM-DD` no fuso America/Fortaleza;
carimbos de criação e edição em ISO. Excluir marca lápide em vez de apagar, para a exclusão poder
viajar entre aparelhos.

Para levar o histórico de um aparelho a outro sem usar a nuvem: Ajustes → Backup → **JSON** e, no
outro, **Restaurar de JSON**. A restauração é somativa — nunca apaga o que já existe e ignora IDs
repetidos.

## Relatório

Na aba Despesas, abaixo dos filtros, **Relatório .json** e **.csv** exportam exatamente o que está
filtrado. Em Ajustes → Backup há o atalho direto do mês.

O JSON traz período, resumo, totais por categoria, banco, pagamento e fatura (em centavos e em reais)
e a lista completa. Como mantém o campo `expenses`, também serve para restaurar.

## Limitações conhecidas

- **Voz contínua não existe no iPhone:** o sistema encerra a escuta na primeira pausa, então a frase
  precisa sair inteira de uma vez. No Android a escuta contínua funciona.
- **Parcelamento marca só a fatura inicial** — não gera lançamentos nas faturas seguintes.
- **O e-mail de login do Supabase tem limite baixo** no plano gratuito: serve para os próprios
  aparelhos, não para muitos usuários.
- Sem backup e sem conta, limpar os dados do site ou desinstalar zera o histórico.

## Backlog

**Fase 2 — automações:** webhook n8n, Evolution API, números de WhatsApp de destino, envio
automático, confirmação real de envio, histórico de disparos, retentativas.

**Fase 3 — evolução:** relatórios financeiros, identificação de despesas recorrentes, parcelas
lançadas em faturas futuras.

Nada disso aparece como opção desabilitada na interface.

## Licença

Defina antes de tornar o repositório público.
