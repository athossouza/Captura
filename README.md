# Captura: app gratuito de captura de tela para Mac, com editor de anotações e biblioteca

**Captura** é um app de **screenshot para macOS**, leve e gratuito, para quem tira prints o dia todo e precisa explicar alguma coisa com eles. Com um atalho, você captura uma região, uma janela ou a tela inteira, marca o que importa com **setas, balões, retângulos, numeração, marca-texto e desfoque**, e cola onde quiser: Slack, e-mail, Teams, Jira, Zendesk, Notion, Google Docs. Tudo fica guardado numa **biblioteca de capturas** pesquisável.

Uma **alternativa ao Snagit** feita para o Mac, sem assinatura e sem licença, só com as funções que realmente se usam no dia a dia.

![Editor do Captura: print anotado com retângulo, balão e numeração](docs/editor.png)

## Por que o Captura existe

Durante anos eu usei o **Snagit, da TechSmith**, para tirar prints no trabalho: documentar erros, explicar uma tela para um cliente, montar um passo a passo, mostrar onde clicar. É uma ferramenta excelente, mas paga, com licença a renovar.

Um dia percebi que eu usava sempre o mesmo pedaço dele: capturar, desenhar uma seta ou um balão, esconder um dado sensível e colar em outro lugar. E, de vez em quando, achar um print antigo na biblioteca. O resto, eu quase nunca abria.

Então decidi fazer a minha própria versão, só com o essencial e do jeito que eu uso: rápida, nativa do macOS e sem custo. Assim nasceu o Captura.

## O que ele faz

- **Captura de tela em um atalho:** região (⌃⇧C), janela (⌃⇧2), tela inteira (⌃⇧3) ou tela inteira com 5 segundos de espera, para pegar menus abertos.
- **Copiar e colar na hora:** a captura já vai para a área de transferência. É só dar ⌘V.
- **Editor de anotações:** seta, retângulo, elipse, texto, balão de fala, numeração de passos (1, 2, 3…), marca-texto, desfoque para esconder senhas e dados pessoais, e recorte.
- **Tudo continua editável:** clique numa seta ou num balão a qualquer momento para mover, esticar, mudar a cor ou a espessura. Desfazer e refazer ilimitados.
- **Biblioteca de capturas:** cada print recebe automaticamente o nome da janela de onde veio (o título do site ou do app), e dá para buscar por nome, app ou data.
- **Arraste e solte:** arraste uma miniatura da biblioteca direto para o Slack, o e-mail ou o Finder, já com um nome de arquivo legível.
- **Exportar em PNG** em alta resolução (Retina).
- **Leve e nativo:** feito em Swift, fica na barra de menus, sem conta, sem nuvem e sem enviar nada para a internet. Suas capturas ficam só no seu Mac.

![Biblioteca do Captura: capturas com nome da janela de origem, app e data](docs/biblioteca.png)

## Baixar

Baixe a versão mais recente em [Releases](../../releases): descompacte o `Captura-x.y-macOS.zip` e arraste o **Captura.app** para Aplicativos.

- Requer **macOS 14 (Sonoma) ou superior** num **Mac com chip Apple** (M1 ou mais novo).
- O build publicado é assinado localmente, não pela Apple. Na primeira vez, abra pelo botão direito › **Abrir**, ou libere em Ajustes do Sistema › Privacidade e Segurança.
- Libere o Captura em **Gravação de Tela** (Ajustes do Sistema › Privacidade e Segurança) e abra o app de novo.

## Perguntas frequentes

**O Captura é gratuito?** Sim. É gratuito, sem assinatura e sem licença para renovar.

**Ele substitui o Snagit?** Para o uso mais comum (capturar, anotar com setas e balões, desfocar, copiar e organizar os prints), sim. Ele não grava vídeo, não faz captura com rolagem nem tem modelos prontos.

**Funciona offline?** Sim. Nada sai do seu computador.

**Onde ficam as minhas capturas?** Em `~/Library/Application Support/Captura/Biblioteca/`, uma pasta por captura, com a imagem original preservada.

---

## Compilar a partir do código

```bash
./build.sh --install
```

Compila, assina, instala em `/Applications/Captura.app` e abre. Só para compilar em `build/`, rode `./build.sh`.

Na primeira captura, o macOS pede permissão de **Gravação de Tela** em
Ajustes do Sistema › Privacidade e Segurança. O app é assinado com o certificado local
"Captura Local Signing" (no Porta-chaves), então a permissão continua valendo depois de recompilar.
Sem esse certificado, o build usa assinatura ad hoc, e a permissão se perde a cada build.

## Atalhos globais

| Atalho | Ação |
|---|---|
| ⌃⇧C | Capturar região (Espaço alterna para janela) |
| ⌃⇧2 | Capturar janela |
| ⌃⇧3 | Capturar tela inteira |
| ⌃⇧L | Abrir a biblioteca |

No menu do ícone também há: **Capturar tela inteira em 5 s** (para menus abertos; depois recorte no editor),
**Copiar automaticamente após capturar** (ligado por padrão: a captura vai direto para a área de transferência; depois de anotar, use Copiar para levar a versão editada) e **Abrir ao iniciar sessão**.

## Editor

| Tecla | Ferramenta |
|---|---|
| V | Selecionar e mover (clique duas vezes num texto ou balão para editar) |
| C | Recortar: arraste a área, Enter aplica, clique simples volta à imagem inteira |
| A | Seta (Shift: ângulos de 45°) |
| R / E | Retângulo / Elipse (Shift: proporcional) |
| T | Texto (Enter confirma, ⌥Enter quebra linha, Esc cancela) |
| B | Balão: arraste do alvo até onde o balão fica |
| N | Numeração 1, 2, 3… |
| H | Marca-texto |
| X | Desfocar (pixeliza dados sensíveis) |

Com **qualquer ferramenta**, clique num objeto para selecioná-lo e arraste para mover. Arraste as **alças** para editar: as pontas da seta (comprimento e direção; Shift trava em 45°), os cantos de retângulos, elipses, marca-texto e desfoque, e a ponta do balão. Retângulos e elipses são pegos pela borda, para dar para desenhar por cima deles. As setas do teclado empurram o objeto (Shift = 10 pt).

Delete apaga a anotação selecionada. Cor e espessura ficam na barra e também se aplicam à anotação selecionada. O editor lembra a última cor e espessura usadas (na primeira vez, Grosso).

⌘C copia a imagem final · ⌘S salva · ⇧⌘S exporta PNG · ⌘Z / ⇧⌘Z desfazem e refazem ·
⌘0 ajusta à janela · ⌘1 tamanho real · ⌘= / ⌘− zoom (ou pinça no trackpad).

## Biblioteca

As capturas ficam em `~/Library/Application Support/Captura/Biblioteca/`, uma pasta por captura:

- `original.png`: a captura, nunca alterada
- `annotations.json`: anotações editáveis
- `meta.json`: nome, app e janela de origem, e recorte
- `rendered.png`: resultado final

Na biblioteca: busque por nome, app ou data, clique duas vezes para reabrir no editor, arraste a miniatura para outro app,
ou use o botão direito para copiar, renomear, mostrar no Finder ou mover para o Lixo.

## Automação

O app aceita comandos por notificação distribuída `app.captura.command`, com o objeto
`region`, `window`, `full`, `library` ou `open:/caminho/imagem.png`.
O log de diagnóstico fica em `~/Library/Application Support/Captura/captura.log`.
Para abrir com outra pasta de biblioteca (por exemplo, para demonstrações): `open -a Captura --args -libraryPath /caminho/da/pasta`.

## Ícone

`swift tools/make-icon.swift .` regenera `Resources/AppIcon.icns`.

---

*Captura é um projeto independente, sem vínculo com a TechSmith. Snagit é marca registrada da TechSmith Corporation.*
