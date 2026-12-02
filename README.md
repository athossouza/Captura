# Captura 1.0

App de captura e anotação de tela para macOS (14 ou superior). Fica na barra de menus.

## Instalar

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
- `meta.json`: nome e recorte
- `rendered.png`: resultado final

Na biblioteca: busque por nome ou data, clique duas vezes para reabrir no editor, arraste a miniatura para outro app,
ou use o botão direito para copiar, renomear, mostrar no Finder ou mover para o Lixo.

## Automação

O app aceita comandos por notificação distribuída `app.captura.command`, com o objeto
`region`, `window`, `full`, `library` ou `open:/caminho/imagem.png`.
O log de diagnóstico fica em `~/Library/Application Support/Captura/captura.log`.

## Ícone

`swift tools/make-icon.swift .` regenera `Resources/AppIcon.icns`.
