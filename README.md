# Captura: app gratuito de captura de tela para Mac, com editor de anotações e biblioteca

🇧🇷 Português · [🇺🇸 English](README.en.md)

**Captura** é um app de **screenshot para macOS**, gratuito e de **código aberto** (licença MIT), para quem tira prints o dia todo e precisa explicar alguma coisa com eles. Com um atalho, você captura uma região, uma janela ou a tela inteira, marca o que importa com **setas, balões, retângulos, numeração, marca-texto e desfoque**, e cola onde quiser: Slack, e-mail, Teams, Jira, Zendesk, Notion, Google Docs. Tudo fica guardado numa **biblioteca de capturas** pesquisável.

Uma **alternativa gratuita ao Snagit** feita para o Mac, sem assinatura e sem licença paga, só com as funções que realmente se usam no dia a dia.

## Veja o Captura em ação

[![Assista ao vídeo promocional do Captura em português](docs/captura-pt-br.jpg)](https://cdn.jsdelivr.net/gh/athossouza/Captura@2af099747924ee060c4a4efcdf3804c8223296e1/docs/captura-pt-br.mp4)

[Assistir no navegador (32 s)](https://cdn.jsdelivr.net/gh/athossouza/Captura@2af099747924ee060c4a4efcdf3804c8223296e1/docs/captura-pt-br.mp4) · [Baixar MP4](https://raw.githubusercontent.com/athossouza/Captura/main/docs/captura-pt-br.mp4)

![Editor do Captura: print anotado com retângulo, balão e numeração](docs/editor.png)

## Por que o Captura existe

Durante anos eu usei o **Snagit, da TechSmith**, para tirar prints no trabalho: documentar erros, explicar uma tela para um cliente, montar um passo a passo, mostrar onde clicar. É uma ferramenta excelente, mas paga, com licença a renovar.

Um dia percebi que eu usava sempre o mesmo pedaço dele: capturar, desenhar uma seta ou um balão, esconder um dado sensível e colar em outro lugar. E, de vez em quando, achar um print antigo na biblioteca. O resto, eu quase nunca abria.

Então decidi fazer a minha própria versão, só com o essencial e do jeito que eu uso: rápida, nativa do macOS e sem custo. Assim nasceu o Captura.

E, se resolveu o meu problema, pode resolver o de outras pessoas também. Por isso ele é **gratuito e de código aberto**: qualquer um pode baixar, usar, estudar e melhorar, sem pagar nada.

## O que ele faz

- **Captura de tela em um atalho:** região (⌃⇧C), janela (⌃⇧2), tela inteira (⌃⇧3) ou tela inteira com 5 segundos de espera, para pegar menus abertos.
- **Ponteiro do mouse no print:** se o ponteiro estiver dentro da área capturada, ele aparece na imagem, como na tela (dá para desligar no menu).
- **Copiar e colar na hora:** a captura já vai para a área de transferência. É só dar ⌘V.
- **Editor de anotações:** seta, retângulo, elipse, texto, balão de fala, numeração de passos (1, 2, 3…), marca-texto, desfoque para esconder senhas e dados pessoais, e recorte.
- **Tudo continua editável:** clique numa seta ou num balão a qualquer momento para mover, esticar, mudar a cor ou a espessura. Desfazer e refazer ilimitados.
- **Biblioteca de capturas:** cada print recebe automaticamente o nome da janela de onde veio (o título do site ou do app), e dá para buscar por nome, app ou data.
- **Arraste e solte:** arraste uma miniatura da biblioteca direto para o Slack, o e-mail ou o Finder, já com um nome de arquivo legível.
- **Exportar em PNG** em alta resolução (Retina).
- **Em português e inglês:** segue o idioma do Mac, ou escolha no menu **Idioma**.
- **Leve e nativo:** feito em Swift, fica na barra de menus, sem conta, sem nuvem e sem enviar nada para a internet. Suas capturas ficam só no seu Mac.

![Biblioteca do Captura: capturas com nome da janela de origem, app e data](docs/biblioteca.png)

## Baixar e instalar

1. Baixe o arquivo `Captura-x.y.z-macOS.zip` da versão mais recente em **[Releases](https://github.com/athossouza/Captura/releases/latest)**.
2. Descompacte (clique duas vezes no .zip) e arraste o **Captura.app** para a pasta **Aplicativos**.
3. Abra o Captura. Na primeira vez, o macOS vai mostrar um aviso de segurança. Veja abaixo como liberar.

### Requisitos

- **macOS 14 (Sonoma) ou superior.**
- Qualquer Mac: com **chip Apple** (M1, M2, M3, M4…) ou com **processador Intel**. O app é universal.

### Aviso de segurança na primeira abertura (é normal)

O Captura é distribuído de graça, fora da App Store, e **não tem a assinatura paga da Apple** (o programa de desenvolvedor custa US$ 99 por ano). Por isso, na primeira vez que você abrir, o macOS mostra uma mensagem como *"O Captura não pode ser aberto porque a Apple não pode verificá-lo"* ou *"não foi possível verificar se está livre de malware"*. Isso não quer dizer que o app tem vírus: só que ele não passou pelo processo pago da Apple. O código está todo aqui, aberto, para quem quiser conferir.

Para liberar, faça uma vez só:

1. Tente abrir o Captura e clique em **OK** (ou **Concluído**) na mensagem.
2. Abra **Ajustes do Sistema › Privacidade e Segurança**.
3. Role até a seção **Segurança**. Vai aparecer *"O Captura foi bloqueado…"*. Clique em **Abrir Mesmo Assim** e confirme com a sua senha ou Touch ID.
4. Abra o Captura de novo e clique em **Abrir**.

No macOS 14 (Sonoma) também funciona clicar com o **botão direito** no Captura.app › **Abrir** › **Abrir**.

Se preferir o Terminal, este comando remove a marca de "baixado da internet" e libera o app:

```bash
xattr -dr com.apple.quarantine /Applications/Captura.app
```

### Permissão de Gravação de Tela

O macOS só deixa um app capturar a tela se você autorizar:

1. Na primeira captura (⌃⇧C), o macOS pede a permissão. Se não pedir, abra **Ajustes do Sistema › Privacidade e Segurança › Gravação de Tela e Áudio do Sistema** (ou **Gravação de Tela**).
2. Ative o **Captura** na lista.
3. **Feche e abra o Captura de novo.** A permissão só passa a valer depois disso.

Ao atualizar para uma nova versão, basta substituir o app em Aplicativos. Normalmente a permissão continua valendo; se as capturas pararem de funcionar, desative e ative o Captura de novo na mesma lista.

## Perguntas frequentes

**O Captura é gratuito?** Sim. É gratuito e de código aberto (licença MIT), sem assinatura e sem licença para renovar.

**Por que ele não está na App Store?** Para continuar gratuito. Publicar na App Store ou assinar o app oficialmente exige pagar a Apple todo ano. Em troca, você libera o app uma vez, como explicado em [Aviso de segurança](#aviso-de-segurança-na-primeira-abertura-é-normal).

**É seguro?** O código-fonte está todo neste repositório. O app não se conecta à internet, não coleta dados e não precisa de conta.

**Ele substitui o Snagit?** Para o uso mais comum (capturar, anotar com setas e balões, desfocar, copiar e organizar os prints), sim. Ele não grava vídeo, não faz captura com rolagem nem tem modelos prontos.

**Funciona offline?** Sim. Nada sai do seu computador.

**Onde ficam as minhas capturas?** Em `~/Library/Application Support/Captura/Biblioteca/`, uma pasta por captura, com a imagem original preservada.

---

## Compilar a partir do código

```bash
./build.sh --install
```

Compila (binário universal, Apple e Intel), assina, instala em `/Applications/Captura.app` e abre. Só para compilar em `build/`, rode `./build.sh`. Para gerar o .zip de uma release, rode `./build.sh --release`.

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
**Mostrar o ponteiro do mouse na captura** (ligado por padrão: o ponteiro aparece na posição em que estava quando você usou o atalho, se estiver dentro da área), **Copiar automaticamente após capturar** (ligado por padrão: a captura vai direto para a área de transferência; depois de anotar, use Copiar para levar a versão editada) e **Abrir ao iniciar sessão**.

**Idioma:** o Captura usa o idioma do macOS (português ou inglês; outros idiomas caem no inglês). Para trocar, use o menu do ícone › **Idioma** › Automático, Português ou English. O app pede para reiniciar e já abre no novo idioma. Também dá para escolher em Ajustes do Sistema › Geral › Idioma e Região › Aplicativos.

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

## Traduções

Os textos ficam em `Resources/<idioma>.lproj/Localizable.strings`. As chaves são o texto em português; `en.lproj` tem a tradução para inglês. Para adicionar um idioma, copie `en.lproj`, traduza os valores e inclua o código do idioma em `CFBundleLocalizations` no `build.sh`.

## Ícone

`swift tools/make-icon.swift .` regenera `Resources/AppIcon.icns`.


## Contribuir

Sugestões e correções são bem-vindas: abra uma [issue](https://github.com/athossouza/Captura/issues) ou envie um pull request.

## Licença

[MIT](LICENSE). Use, copie, modifique e distribua à vontade, inclusive comercialmente, mantendo o aviso de copyright.

---

*Captura é um projeto independente, sem vínculo com a TechSmith. Snagit é marca registrada da TechSmith Corporation.*
