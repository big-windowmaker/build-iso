<p align="center">
  <img src="https://raw.githubusercontent.com/big-windowmaker/big-wm/main/themes/logo/big-wm.svg" width="120" alt="Logo do Big WindowMaker">
</p>

<h1 align="center">build-iso</h1>

<p align="center">
  <b>A ISO de teste do Big WindowMaker: gerada, iniciada e instalada em máquinas virtuais a cada execução.</b>
</p>

<p align="center">
  <a href="https://github.com/big-windowmaker/build-iso/actions/workflows/build-iso.yml"><img src="https://github.com/big-windowmaker/build-iso/actions/workflows/build-iso.yml/badge.svg" alt="Build ISO"></a>
  <a href="https://github.com/big-windowmaker/build-iso/releases"><img src="https://img.shields.io/github/v/release/big-windowmaker/build-iso?include_prereleases&label=ISO" alt="Última ISO"></a>
  <img src="https://img.shields.io/badge/fase-RC%204-2d85c6" alt="Fase RC 4">
  <img src="https://img.shields.io/badge/boot-BIOS%20%C2%B7%20UEFI-555" alt="BIOS e UEFI">
  <img src="https://img.shields.io/badge/licen%C3%A7a-GPL--3.0-blue" alt="Licença GPL-3.0">
</p>

<p align="center">
  <a href="#-baixar-e-experimentar">Baixar</a> ·
  <a href="#-capturas-da-iso">Capturas</a> ·
  <a href="#-como-a-iso-é-feita">Como é feita</a> ·
  <a href="#-o-que-o-workflow-faz">Workflow</a> ·
  <a href="#fontes-dos-pacotes-uma-variável">Fontes</a> ·
  <a href="#-smoke-test-o-que-é-verificado">Testes</a> ·
  <a href="#-como-executar">Executar</a> ·
  <a href="#-baixar-a-iso-de-um-run">Artefatos</a> ·
  <a href="#-contribuir">Contribuir</a> ·
  <a href="#-créditos">Créditos</a> ·
  <a href="#-in-english">English</a>
</p>

Pipeline do GitHub Actions que gera a ISO live da edição **Big WindowMaker**
(`bigcommunity/wmaker`) da BigCommunity, usando o motor de ISO da BigLinux
sem modificá-lo, e a testa de verdade: boot BIOS e UEFI até a sessão live,
instalação pelo Calamares e login no sistema instalado pelo wdm.

> **Release candidate (RC 4).** A ISO é montada com um repositório local **não assinado**
> (`[bigwm-local]`, os artefatos de CI dos outros repositórios), que só existe
> no build, e é publicada como *pre-release*. O sistema instalado atualiza os
> pacotes do Big WindowMaker pelo repositório **assinado**
> [`[big-wm]`](https://github.com/big-windowmaker/repo), conferido pelo openQA
> em cada build (`bigwm_update`).

> **Sessão live (resolvido).** A sessão live só chega ao Window Maker com o
> patch do `biglinux-livecd` em que o `startbiglive` executa o `startbigwm`;
> sem ele o login entra em loop. A ISO usa o `biglinux-livecd` do
> [fork do Big WindowMaker](https://github.com/big-windowmaker/biglinux-livecd),
> compilado pelo [packages](https://github.com/big-windowmaker/packages/tree/main/biglinux-livecd),
> que já tem o patch. O smoke test continua conferindo e **reprova a ISO**
> se ele faltar (`require_livecd_patch: true`), até a mudança entrar no
> `biglinux-livecd` da BigLinux.

## 💿 Baixar e experimentar

1. Na [última release](https://github.com/big-windowmaker/build-iso/releases)
   (pre-release: o atalho "latest" do GitHub não as mostra), baixe as **três
   partes** `.iso.7z.001`, `.002` e `.003` e o `SHA256SUMS` para a mesma pasta.
   A ISO tem cerca de 5 GiB e o GitHub limita cada arquivo a 2 GB.
2. Confira, junte e confira de novo:

   ```sh
   grep '\.7z\.' SHA256SUMS | sha256sum -c   # as três partes; falha se faltar uma
   7z x big-windowmaker_*.iso.7z.001         # junta a ISO (pacote 7zip)
   grep '\.iso$' SHA256SUMS | sha256sum -c    # a .iso
   ```
3. Experimente numa máquina virtual (4 GiB de RAM, 2 CPUs):

   ```sh
   qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 -cdrom big-windowmaker_*.iso \
     -boot d -vga virtio -display gtk
   ```

   ou grave num pendrive (`sudo dd if=big-windowmaker_*.iso of=/dev/sdX bs=4M
   status=progress oflag=sync`, com **o dispositivo certo**: o conteúdo dele
   é apagado).
4. A live entra direto, sem tela de login: o assistente pede idioma, teclado
   e tema e abre a área de trabalho. O usuário é **bigwindowmaker** e a senha,
   **big** (para o `sudo` e para entrar de novo, se você encerrar a sessão).
   O ícone **Instalar o sistema** abre o Calamares. Problemas:
   [issues](https://github.com/big-windowmaker/build-iso/issues).

Guia completo, com requisitos e problemas comuns, no
[perfil da organização](https://github.com/big-windowmaker).

## 📸 Capturas da ISO

RC 1 em máquina virtual (QEMU/KVM, UEFI), 13/12/2026:

| | |
|---|---|
| ![Menu do GRUB com o tema do Big WindowMaker](https://raw.githubusercontent.com/big-windowmaker/.github/main/profile/images/iso-grub.png) | ![Sessão live do Big WindowMaker](https://raw.githubusercontent.com/big-windowmaker/.github/main/profile/images/iso-sessao-live.png) |
| GRUB | Sessão live |
| ![Calamares: particionamento](https://raw.githubusercontent.com/big-windowmaker/.github/main/profile/images/iso-calamares-particoes.png) | ![Sistema instalado na sessão Wayland](https://raw.githubusercontent.com/big-windowmaker/.github/main/profile/images/iso-instalado-wayland.png) |
| Instalação pelo Calamares | Sistema instalado (Wayland) |

## 🏭 Como a ISO é feita

```mermaid
flowchart LR
  subgraph Fontes["Artefatos de CI (push em main)"]
    BW[big-wm] --> R
    TD[tabbed-dock] --> R
    CC[big-wm-clock-calendar] --> R
    DC[big-wm-dockapp-center] --> R
    DR[big-wm-display-resolution] --> R
    BK[big-keyboard] --> R
    BR[big-recovery] --> R
    FV[big-wm-fileviewer] --> R
    PK[packages: windowmaker, wlmaker,<br/>dockapps, wdm, temas, libthunarx, livecd...] --> R
  end
  R[(repositório local<br/>bigwm-local)] --> V[resolve<br/>simulação pacman]
  P[iso-profiles<br/>bigcommunity/wmaker] --> V
  V --> B[buildiso<br/>motor BigLinux]
  B --> ISO[(ISO)]
  ISO --> S[smoke test<br/>QEMU BIOS e UEFI]
  ISO --> I[instalação<br/>Calamares + login wdm]
  S --> REL[pre-release]
  I --> REL
```

## 🔄 O que o workflow faz

`.github/workflows/build-iso.yml` — gatilhos: `workflow_dispatch` e agendamento
diário (05:17 UTC, ISO *testing* com os valores padrão, sem publicar): o
histórico mostra os dias seguidos com smoke e openQA verdes, critério da Beta.

| Job | Privilégios | O que faz |
|---|---|---|
| `lint` | `contents: read`, sem contêiner | Valida as entradas (regex/allowlist); faz checkout de `big-windowmaker/iso-profiles` no ref pedido e fixa o SHA resultante para os jobs seguintes; confere os links simbólicos de `bigcommunity/wmaker` (`scripts/check-symlinks.sh`); confere que os pacotes esperados estão em `Packages-Desktop`; roda `pytest tests/` do iso-profiles; `bash -n` e `shellcheck` em `scripts/`. |
| `local-repo` | `contents: read`, `actions: read` | Baixa os pacotes dos artefatos de CI (`scripts/fetch-package-artifacts.sh`), monta o repositório `[bigwm-local]` com `repo-add` num contêiner Manjaro **sem rede** (`scripts/make-local-repo.sh`) e o publica como artefato (retenção de 3 dias). |
| `resolve` | `contents: read` | Simula, num contêiner Manjaro com `[bigwm-local]` na frente, a instalação de `Packages-Root`, `Packages-Desktop` e `Packages-Live` da edição (`scripts/resolve-edition.sh`, com o pacman de verdade: a Cloudflare do `repo.communitybig.org` barra o `curl` dos runners). Um pacote que não resolve reprova em minutos, antes do build; o resultado vai para o resumo do run. |
| `build` | `contents: read`; contêiner `--privileged` | Roda `build-iso/build-iso.sh` de `biglinux/iso-profiles` **fixado por commit** (`ENGINE_SHA`) no **mesmo contêiner, fixado pelo mesmo digest**, que o workflow *Build ISO* da BigLinux usa, com `PROFILES_ROOT` apontando para o checkout dos perfis, `DISTRONAME=bigcommunity`, `EDITION=wmaker`. Injeta `[bigwm-local]` logo antes do `buildiso` (`scripts/run-engine.sh`). Gera `.iso`, `.iso.sha256`, `.iso.pkgs` (lista de pacotes), o manifesto do repositório local e `.build-info` (commits do motor e dos perfis); confere que a ISO recebeu as versões do repositório local (`scripts/check-iso-packages.sh`). Artefato com retenção de 3 dias. |
| `smoke-test` | `contents: read` | Boot da ISO em QEMU/KVM, BIOS e UEFI (OVMF), até a sessão live, e prova de que a sessão Window Maker é utilizável (`scripts/smoke-test.sh`; critérios abaixo). Logs e capturas de tela ficam como artefato por 7 dias. |
| `install-test` | `contents: read` | Instalação real pelo Calamares (BIOS e UEFI): "Apagar disco", usuário, instalação, reinício pelo disco instalado, login pelo wdm (com a senha no BIOS e com "Entrar automaticamente" no UEFI), sessão `big-wm`, atualização, sessão Wayland (experimental) e saúde do sistema, com o harness openQA da BigLinux fixado por SHA + patches e overlay deste repositório (`scripts/install-test.sh`, [`openqa/README.md`](openqa/README.md)). Resultados, logs do Calamares, capturas e vídeo ficam como artefato `install-<firmware>-<run>` por 7 dias. |
| `release` | `contents: write`, environment `iso-release` | Só em `workflow_dispatch` com `publish: true` e depois do smoke test e do teste de instalação aprovados nos dois firmwares: confere o sha256, gera `SHA256SUMS`, divide a ISO em partes 7z se passar de 2 GiB (limite por asset) e cria uma **pre-release** (`scripts/publish-release.sh`). |

Outros workflows:

| Workflow | Gatilho | O que faz |
|---|---|---|
| `publish-release.yml` (*Publicar ISO aprovada*) | `workflow_dispatch` com `run_id` | Publica como pre-release a ISO de um run do `build-iso.yml` que já passou, sem refazer o pipeline: confere pela API que os jobs `ISO`, `Smoke test (bios/uefi)` e `Instalação (bios/uefi)` daquele run terminaram com `success`, baixa o artefato `iso-<run_id>` e chama o mesmo `scripts/publish-release.sh`. Roda no environment `iso-release`. |
| `diagnose-repos.yml` (*Diagnóstico dos repositórios*) | `workflow_dispatch` | Mostra o que os servidores da BigLinux e da BigCommunity respondem a um runner (status, cabeçalhos `cf-*`), com e sem o user-agent do pacman. |
| `mirror-openqa-image.yml` | `workflow_dispatch` | Copia a imagem do `isotovideo` usada pelo teste de instalação para o `ghcr.io/big-windowmaker`, fixada por digest em `openqa/upstream.env`. |

Entradas do `workflow_dispatch`:

| Entrada | Valores | Padrão |
|---|---|---|
| `branch` | `testing`, `stable` (repositórios BigCommunity/BigLinux) | `testing` |
| `kernel` | `lts`, `oldlts`, `latest`, `big` (seletores do motor) | `lts` |
| `profiles_ref` | branch, tag ou SHA de `big-windowmaker/iso-profiles` | `main` |
| `require_livecd_patch` | reprovar se o `biglinux-livecd` não tiver o patch | `true` |
| `publish` | publicar como pre-release | `false` |

O Manjaro é sempre `stable`. Nome da ISO:
`big-windowmaker_TESTING_<data>_k<kernel>.iso` (testing) ou
`big-windowmaker_<data>_k<kernel>.iso` (stable), com o rótulo de volume
`BIG_WINDOWMAKER_LIVE`. O motor os monta a partir do `DISTRONAME`
(`bigcommunity`, a estrutura dos perfis); o `scripts/run-engine.sh` troca o
nome e o rótulo para os da edição.

### Fontes dos pacotes (uma variável)

As fontes do repositório local estão **numa única variável**, `PACKAGE_SOURCES`,
no topo do workflow — uma fonte por linha, `<dono/repo> <workflow> <artefato>`:

```text
big-windowmaker/big-wm    ci.yml     big-wm-packages
big-windowmaker/tabbed-dock ci.yml   tabbed-dock-packages
big-windowmaker/big-wm-clock-calendar ci.yml clock-calendar-packages
big-windowmaker/big-wm-dockapp-center ci.yml dockapp-center-packages
big-windowmaker/big-wm-display-resolution ci.yml display-resolution-packages
big-windowmaker/big-keyboard ci.yml  big-keyboard-packages
big-windowmaker/big-recovery ci.yml  big-recovery-packages
big-windowmaker/big-wm-fileviewer ci.yml fileviewer-packages
big-windowmaker/packages  build.yml  packages-big-wm-keyring
big-windowmaker/packages  build.yml  packages-windowmaker
big-windowmaker/packages  build.yml  packages-wlmaker
big-windowmaker/packages  build.yml  packages-big-dockapps
big-windowmaker/packages  build.yml  packages-biglinux-livecd
big-windowmaker/packages  build.yml  packages-gtk-nocsd
big-windowmaker/packages  build.yml  packages-qtstep-kvantum
big-windowmaker/packages  build.yml  packages-onestepback-gtk-theme
big-windowmaker/packages  build.yml  packages-retrothemes-firefox
big-windowmaker/packages  build.yml  packages-wdm
big-windowmaker/packages  build.yml  packages-wmake-zones
big-windowmaker/packages  build.yml  packages-wmpulsemixer
big-windowmaker/packages  build.yml  packages-libthunarx
big-windowmaker/packages  build.yml  packages-libxfce4ui
big-windowmaker/packages  build.yml  packages-labwc
```

| Repositório de origem | Workflow | O que entra na ISO |
|---|---|---|
| [big-wm](https://github.com/big-windowmaker/big-wm) | `ci.yml` | sessões X11 e Wayland, temas, nome do sistema, tela de bloqueio, temas do GRUB e do Plymouth |
| [tabbed-dock](https://github.com/big-windowmaker/tabbed-dock) | `ci.yml` | o Dock com Abas e o controlador dele |
| [big-wm-clock-calendar](https://github.com/big-windowmaker/big-wm-clock-calendar) | `ci.yml` | o Relógio e Calendário do Dock |
| [big-wm-dockapp-center](https://github.com/big-windowmaker/big-wm-dockapp-center) | `ci.yml` | a Central de DockApps e o catálogo dela |
| [big-wm-display-resolution](https://github.com/big-windowmaker/big-wm-display-resolution) | `ci.yml` | Configurações > Monitores |
| [big-keyboard](https://github.com/big-windowmaker/big-keyboard) | `ci.yml` | o teclado virtual |
| [big-recovery](https://github.com/big-windowmaker/big-recovery) | `ci.yml` | a sessão "Recuperação do sistema" da tela de login |
| [big-wm-fileviewer](https://github.com/big-windowmaker/big-wm-fileviewer) | `ci.yml` | o gerenciador de arquivos |
| [packages](https://github.com/big-windowmaker/packages) | `build.yml` | Window Maker, wlmaker, dockapps, wdm, wmake-zones, wmpulsemixer, temas retrô, gtk-nocsd, a libthunarx e o libxfce4ui 4.21 do gerenciador de arquivos, o labwc da recuperação, o chaveiro do `[big-wm]` e o `biglinux-livecd` |

`big-windowmaker/packages` publica um artefato por diretório de pacote
(`packages-<diretório>`). `EXPECTED_PACKAGES` lista o que precisa sair do
repositório local e estar na ISO: big-wm-session, big-wm-wayland,
big-wm-themes, big-wm-name, big-wm-lockscreen, grub-theme-big-wm,
plymouth-theme-big-wm, big-wm-tabbed-dock, big-wm-clock-calendar,
big-wm-dockapp-center, big-wm-dockapp-catalog,
big-wm-display-resolution, big-keyboard, big-recovery, windowmaker, wlmaker,
wmake-zones, wdm, big-wm-fileviewer, os temas (qtstep-kvantum, onestepback-gtk-theme,
retrothemes-firefox), gtk-nocsd, biglinux-livecd, big-wm-keyring e os
dockapps (com o wmpulsemixer, o volume padrão do Dock). O lint confere que
cada um está nas listas do perfil e o build, que a ISO recebeu a versão do
repositório local; faltar qualquer um é erro. O `libthunarx`, o
`libxfce4ui` e o `labwc` ficam de fora da lista de propósito: são só
dependências do `big-wm-fileviewer` (pede `>= 4.21.8`; o `[extra]` tem a 4.20)
e do `big-recovery`.

Para cada fonte, `fetch-package-artifacts.sh` escolhe o artefato mais recente
que: tem o nome exato e não expirou; vem de um run do workflow indicado; do
evento `push` no branch `main`; concluído com `success`; e cujo
`head_repository` é o próprio repositório (exclui PRs de forks, que também
podem ter `head_branch == main`). O zip baixado precisa ter o sha256 igual ao
`digest` informado pela API e conter só arquivos simples. A proveniência
(repositório, run, commit, digest) vai para `bigwm-local.sources.tsv`, que
acompanha a ISO.

## 📦 Como o repositório local é injetado

O `buildiso` (manjaro-tools) monta os chroots da ISO com
`/usr/share/manjaro-tools/pacman-multilib.conf` (x86_64; `pacman-default.conf`
nas outras arquiteturas) — ver `get_pacman_conf` em `lib/util-iso.sh` do
manjaro-tools. Esses arquivos:

1. pertencem ao pacote `manjaro-tools-base-git`, que o motor atualiza/instala
   em `prepare_host` (`pacman -Syu` e `pacman -S --needed manjaro-tools-*`):
   uma atualização substitui os arquivos e apagaria uma injeção feita antes do
   motor;
2. recebem, em `configure_build_repos`, `[biglinux-priority]` (antes de
   `[core]`) e as seções `community-*`/`biglinux-*` (`append_build_repos`);
3. não são mais tocados até o `buildiso`, que os passa ao `mkchroot`/`basestrap`
   (`-C`).

Por isso `scripts/run-engine.sh` carrega o motor com `source` (interface que o
motor suporta: é como os testes dele o usam), confere que `main()` chama
`prepare_host` → `configure_build_repos` → `run_build` nessa ordem, embrulha
`run_build` e chama o `main()` original. Imediatamente antes do `buildiso`:

- `scripts/inject-local-repo.sh` insere, **acima de todas as seções** (o pacman
  usa o primeiro repositório que tem o pacote, e o nosso `windowmaker` precisa
  vencer o do `[extra]`):

  ```ini
  [bigwm-local]
  SigLevel = Optional TrustAll
  Server = file:///srv/bigwm-local
  ```

  e recusa o arquivo se `TrustAll` aparecer em qualquer outra seção;
- `scripts/preflight-local-repo.sh` sincroniza os bancos num `dbpath`
  temporário e confere que cada pacote do manifesto resolve a partir de
  `[bigwm-local]` — falha em segundos, não depois de uma hora de build.

O `file://` é lido pelo pacman do contêiner (o `basestrap` instala com
`pacman --root`), não de dentro do chroot. O único pacman que roda dentro de um
chroot (`copy_from_cache`, imagem mhwd) usa o `pacman.conf` do perfil, que não
recebe `[bigwm-local]`; pelo mesmo motivo **o repositório local não vai para a
ISO** (o `/etc/pacman.conf` instalado é o do perfil). Depois do build,
`check-iso-packages.sh` confere na lista `.pkgs` que a ISO tem exatamente as
versões do repositório local. Os pacotes de `Packages-Live` (o
`biglinux-livecd`) ficam na camada live (`livefs.sfs`) e não entram no
`.pkgs`: para eles o script extrai o `livefs.sfs` da ISO (`xorriso`) e procura
`var/lib/pacman/local/<nome>-<versão>` (`unsquashfs -l`).

## 🧪 Smoke test: o que é verificado

Não instala nada (isso é o `install-test`, abaixo). É um teste curto e
autocontido, rodado para
`bios` (SeaBIOS) e `uefi` (OVMF sem Secure Boot), com KVM, 4 GiB de RAM e
`-no-reboot`:

1. O firmware dá boot pela ISO e o **GRUB da ISO** aparece; o script
   interrompe a contagem (tecla `Home`), abre a entrada padrão
   (`1 - Start Big WindowMaker`) e insere no topo
   `set kopts="${kopts} console=tty0 console=ttyS0,115200 systemd.journald.forward_to_console=1 systemd.debug_shell=ttyS1"`.
   Nenhum outro parâmetro muda; a ISO não é alterada. O debug shell existe só
   nesta VM de teste.
2. **Boot**: o debug shell responde na serial 1 → kernel, initramfs e systemd
   subiram pela entrada padrão.
3. **wdm** e **login-automatico**: `display-manager.service` (o wdm) fica
   `active` (`wdm`) e a sessão live entra sozinha (`wdmAutoLogin`), sem a tela
   de login (`login-automatico`).
4. **Xorg**: há um processo `Xorg`.
5. **Sessão live**: o logind tem a sessão do usuário `bigwindowmaker`. Se o
   login automático falhar, `login-automatico` reprova e o teste entra pela tela do wdm
   (senha `big`) para conferir o resto.
6. **Patch do livecd**: `/usr/bin/startbiglive` chama `startbigwm`. Sem o
   patch, reprova (ou vira aviso com `require_livecd_patch: false`).
7. **Window Maker**: depois de fechar o assistente live (simula o usuário
   concluindo-o), aparece um processo `wmaker` do usuário live. Vira aviso se o
   item 6 foi rebaixado e o patch não está presente.
8. **Tela**: a captura final tem ≥ 64 cores distintas (não é tela preta nem
   só texto).

**Sessão utilizável** (desligável com `--usability false`; só quando o item 7
passou). Os comandos rodam como o usuário live com o ambiente do próprio
processo `wmaker` (`DISPLAY`, `XAUTHORITY`, D-Bus), e as janelas são lidas do
servidor X pela EWMH com `scripts/smoke-x11-probe.py` (só libX11 via ctypes,
enviado à VM pela serial):

9. **EWMH**: `_NET_SUPPORTING_WM_CHECK` aponta para "Window Maker" (o WM
   gerencia o display `:0`).
10. **Dock**: Relógio e Calendário, wmsystemtray, wmpulsemixer (ou o wmix,
    se o usuário o deixou no lugar), wmcpuload, wmmemload e wmnet rodando
    (AutoLaunch do `WMState` padrão).
11. **Menu raiz**: F12 abre o menu do Window Maker (a tela muda).
12. **Terminal**: `xdg-terminal-exec` abre uma janela nova gerenciada pelo WM
    e ela **aparece na tela** (`terminal-visivel`: a captura de antes e a de
    depois diferem em pelo menos `SMOKE_MIN_WINDOW_BYTES` bytes — uma janela
    mapeada que o compositor não desenha reprova).
13. **Instalador**: `calamares-biglinux_polkit` (o atalho de instalação da
    live) abre uma janela nova, que também precisa aparecer na tela
    (`instalador-visivel`).

**Métricas** (informativas): a saída literal de `scripts/vm-metrics.sh`,
executado como root na VM, vai para `metrics-sessao.txt` logo depois que a
sessão sobe (`systemd-analyze` e `blame`, `free -m`, processos, RSS do usuário
e do `wmaker`, unidades com falha do sistema e do usuário, `journalctl -b -p
err`, `coredumpctl list`, `df -h /`) e para `metrics-ocioso.txt` (memória)
depois de `SMOKE_IDLE_SECONDS` (300; 0 desliga).

Informativo: unidades systemd com falha e se o assistente estava rodando. O
artefato `smoke-<firmware>-<run>` guarda `serial0.log` (kernel + journal
completo), `serial1.log` (sondas), capturas `.ppm`/`.png` (menu do GRUB,
entrada editada, boot, final e `30-area-de-trabalho`, `31-menu-raiz`,
`32-terminal`, `33-instalador`), o comando do QEMU e `result.txt`.

Rodar localmente (sem root; precisa de `/dev/kvm`):

```bash
scripts/smoke-test.sh --iso big-windowmaker_*.iso --firmware bios --out /tmp/smoke-bios
scripts/smoke-test.sh --iso big-windowmaker_*.iso --firmware uefi --out /tmp/smoke-uefi \
  --ovmf-code /usr/share/edk2/x64/OVMF_CODE.4m.fd --ovmf-vars /usr/share/edk2/x64/OVMF_VARS.4m.fd
```

## 💽 Teste de instalação

`scripts/install-test.sh` instala a ISO pelo Calamares numa VM (particionamento
automático, usuário com senha aleatória), reinicia pelo disco instalado, faz
login pela tela do wdm (`wdmLogin`) e confere a sessão `big-wm`,
o Dock, a saúde do sistema, um `pacman -Syu` e a sessão Wayland
(experimental: falha vira *softfail*). Usa
o harness openQA da BigLinux (`biglinux/iso-profiles`, fixado por commit em
`openqa/upstream.env`) com patches mínimos e um overlay deste repositório;
detalhes, lista de módulos e limites em [`openqa/README.md`](openqa/README.md).

```bash
scripts/install-test.sh --iso big-windowmaker_*.iso --plan bios --out /var/tmp/install-bios
scripts/install-test.sh --iso big-windowmaker_*.iso --plan uefi --out /var/tmp/install-uefi \
  --ovmf-code /usr/share/edk2/x64/OVMF_CODE.4m.fd --ovmf-vars /usr/share/edk2/x64/OVMF_VARS.4m.fd
```

Precisa de `docker`, `/dev/kvm`, `git`, `patch`, `ruby` e `python3`; sem root.
O veredito fica em `<out>/artifacts/report/RESULTADO.md`.

## 🚀 Como executar

Pela aba *Actions* → *Build ISO* → *Run workflow*, ou:

```bash
gh workflow run build-iso.yml -R big-windowmaker/build-iso \
  -f branch=testing -f kernel=lts -f profiles_ref=main \
  -f require_livecd_patch=true -f publish=false
```

Antes de rodar, os CIs de origem precisam ter um run de push em `main` bem
sucedido com artefatos não expirados (ver *Limites*). Como o `packages`
compila só os diretórios alterados, cada artefato pode vir de um run
diferente. O escolhido para cada fonte é o do run mais recente de push em
`main`, concluído com sucesso, que tenha aquele artefato ainda válido:

```bash
# runs elegíveis, do mais novo ao mais antigo
gh run list -R big-windowmaker/packages -w build.yml -b main -e push -s success -L 20
# artefatos ainda válidos de um desses runs
gh api repos/big-windowmaker/packages/actions/runs/<run>/artifacts \
  --jq '.artifacts[] | select(.expired | not) | .name'
```

O que a ISO recebeu de fato fica em `bigwm-local.sources.tsv` (repositório,
run, commit e digest de cada artefato), no artefato `iso-<run_id>` e na
release.

O pipeline completo (build, smoke tests e instalação nos dois firmwares)
leva de meia hora a algumas horas; o build sozinho tem limite de 300 min.

Para publicar uma ISO já aprovada sem gerar outra:

```bash
gh workflow run publish-release.yml -R big-windowmaker/build-iso -f run_id=<id do run>
# versão com nome: título, notas, README da organização e o arquivo
# (big-windowmaker_RC1_<data>_k618-rNN.iso) dizem "RC 1"
gh workflow run publish-release.yml -R big-windowmaker/build-iso -f run_id=<id do run> -f versao="RC 1"
```

Depois de publicar, o mesmo workflow gera o trecho "Baixar a ISO" do README da
organização (links, data, tamanhos, partes e o SHA-256 lido do `SHA256SUMS`
da release): a diferença fica no resumo do run e o README completo no
artefato `readme-org-<tag>`. Para aplicar num clone de `big-windowmaker/.github`
(troque a tag pela que foi publicada):

```bash
python3 scripts/org-readme.py --tag big-windowmaker_TESTING_2026-11-24_k618-r62 ../.github/profile/README.md
# versão com nome: o mesmo --versao da publicação
python3 scripts/org-readme.py --tag big-windowmaker_RC1_<data>_k618-rNN --versao "RC 1" ../.github/profile/README.md
```

## 📥 Baixar a ISO de um run

Cada run guarda a ISO candidata (`iso-<run_id>`: `.iso`, `.iso.sha256`,
`.iso.pkgs`, `.build-info` e `bigwm-local.sources.tsv`) e o repositório local
(`bigwm-local-<run_id>`) por 3 dias; os logs e capturas dos testes
(`smoke-<firmware>-<run_id>`, `install-<firmware>-<run_id>`) por 7.

```bash
gh run list -R big-windowmaker/build-iso -w build-iso.yml -L 5
gh run download <run_id> -R big-windowmaker/build-iso -n iso-<run_id> -D iso
gh run download <run_id> -R big-windowmaker/build-iso -n smoke-uefi-<run_id> -D smoke-uefi
cd iso && sha256sum -c ./*.iso.sha256
```

## 🔧 Configuração necessária do repositório

- **Environment `iso-release`** (*Settings → Environments*): revisor
  obrigatório e *Deployment branches* restrito a `main`. O job `release` só
  roda nele; sem o environment configurado, qualquer pessoa com permissão de
  disparar o workflow publicaria a pre-release.
- *Settings → Actions → General*: *Workflow permissions* = **read**
  (o workflow declara `permissions: {}` e concede o mínimo por job; só
  `release` recebe `contents: write`).
- **Secret opcional `ARTIFACTS_READ_TOKEN`**: token *fine-grained* (ou de um
  GitHub App) somente leitura de **Actions** nos repositórios de
  `PACKAGE_SOURCES`. Usado só no job `local-repo` (ver *Limites*).
- Proteção do branch `main` e `CODEOWNERS` (regra 8 do relatório 04).
- Dependabot (`.github/dependabot.yml`) mantém os SHAs das actions.

## 🧭 Fase 1 e fase 2

Conforme o relatório 04 (seções 4 e 7) e a ADR-0001 (D5):

**Fase 1.** A edição `bigcommunity/wmaker` vive no fork
`big-windowmaker/iso-profiles` (branch `main`). Desde 2026-11-26 isso é
definitivo: a edição não será enviada ao `big-comm/iso-profiles`, e os
pacotes vão para o repositório próprio `[big-wm]`, não para os `community-*`.
O build monta a ISO com o repositório local não assinado e não usa segredos;
a ISO tem `.sha256` e `SHA256SUMS`, sem assinatura.

**Fase 2 (em andamento).** Feito em 2026-11-26: chave própria, `big-wm-keyring`
e o repositório assinado [`[big-wm]`](https://github.com/big-windowmaker/repo)
no `pacman.conf` do sistema instalado. Falta o resto:

Chave própria (primária offline, **subchave só de assinatura** com
validade no secret do environment `iso-release`), pacote `bigwm-keyring`,
repositório `bigwm-*` com banco assinado (`repo-add --sign`,
`SigLevel = Required` só nessas seções), `SHA256SUMS.sig`, atestado de
proveniência (`actions/attest-build-provenance`) e gate de boot obrigatório.
Com pacotes em repositório assinado, o job `local-repo`, a injeção e o
`TrustAll` deixam de existir; o ideal é que o motor da BigLinux ganhe suporte a
repositórios e keyrings extras (`EXTRA_REPOS`/`EXTRA_KEYRINGS`) e a um terceiro
produto, em vez da injeção feita aqui.

## 🚧 Limites e riscos conhecidos

- **Artefatos entre repositórios.** O `GITHUB_TOKEN` é um token de instalação
  restrito a este repositório. Para repositórios públicos, listar artefatos e
  runs funciona até sem autenticação, mas **baixar o zip exige autenticação**
  (HTTP 401 anônimo); a documentação do `actions/download-artifact` pede um
  token com `actions: read` no repositório de origem. O job tenta com
  `ARTIFACTS_READ_TOKEN` e, se ele não existir, com o `GITHUB_TOKEN`; se o
  download falhar, configure o secret.
- **Retenção.** Os CIs de origem guardam os pacotes por 30 dias. Só vale o
  artefato de um run disparado por push em `main` (um `workflow_dispatch`
  não serve). No `packages`, que compila só os diretórios alterados, renovar
  um artefato vencido (por exemplo, `packages-wdm`) exige um push que mude
  aquele diretório (um `pkgrel` novo) ou `ci/`, que recompila todos; um
  merge que mexe em outro pacote não o renova.
- **`packages` compila só o que mudou.** Cada artefato `packages-<dir>` é
  procurado separadamente; os pacotes podem vir de runs diferentes. Um run de
  `packages` com qualquer perna da matriz falhando não é aceito (exige-se
  `success` do run inteiro).
- **Pacotes não assinados.** `SigLevel = Optional TrustAll` vale só para
  `[bigwm-local]`, que só existe dentro do contêiner de build. Não reutilize o
  diretório do repositório como repositório remoto.
- **Motor e contêiner de terceiros.** O motor fica fixado por SHA
  (`ENGINE_SHA`), mas clona `biglinux/biglinux-key` e `big-comm/community-keyring`
  sem fixar commit e consulta kernel.org / `biglinux/linux-latest` para
  resolver o kernel. A imagem `xivastudio/biglinux_build_package` é a mesma da
  BigLinux, fixada pelo mesmo digest, mas não tem Dockerfile público. Ao
  atualizar `ENGINE_SHA`, copie o digest do `build-iso.yml` da BigLinux nesse
  commit e revise `build-iso/build-iso.sh` (o `run-engine.sh` falha se a ordem
  das etapas mudar).
- **Teste de instalação.** Depende do harness openQA da BigLinux (fixado por
  SHA, patches aplicados sem fuzz) e de uma imagem do `isotovideo` fixada por
  digest no registry do openSUSE, que guarda poucas versões; ver *Limites* em
  [`openqa/README.md`](openqa/README.md).
- **Edição do GRUB no smoke test.** A edição do GRUB por teclas depende do layout do `kernels.cfg`
  do perfil (`boot_<distro> ... ${kopts}`); se o perfil mudar isso, o teste
  falha em "boot" e as capturas `01-grub-menu`/`02-grub-editada` mostram o
  motivo.
- **Tamanho e tempo.** ISO de ~5 GB (na release, três partes 7z de até
  2 GB, mais o manifesto do repositório local, a proveniência, a lista de
  pacotes e o `.build-info`); o build leva de 20 min a algumas horas, conforme
  o cache dos espelhos (timeout de 300 min), no disco `/mnt` do runner
  hospedado.

## 📌 Atualizar fixações

```bash
# Motor da BigLinux
gh api repos/biglinux/iso-profiles/commits/main --jq .sha
# SHA de uma action (tags anotadas precisam ser desreferenciadas)
tag=$(gh api repos/actions/checkout/releases/latest --jq .tag_name)
gh api repos/actions/checkout/git/ref/tags/$tag --jq '.object'
```

## 🤝 Contribuir

- Problemas da ISO (boot, sessão live, instalação): [issues](https://github.com/big-windowmaker/build-iso/issues),
  com o firmware (BIOS ou UEFI), a máquina (física ou VM) e, se houver, o
  `result.txt` e as capturas do smoke test.
- Mudanças no pipeline: *pull request* com o `shellcheck` dos scripts limpo;
  guia: [CONTRIBUTING](https://github.com/big-windowmaker/.github/blob/main/CONTRIBUTING.md).
- Pacotes e perfil ficam em [packages](https://github.com/big-windowmaker/packages)
  e [iso-profiles](https://github.com/big-windowmaker/iso-profiles).

## 🙏 Créditos

### Mantenedores do Big WindowMaker

- **Rafael Ruscher** — <rruscher@gmail.com>
- **Barnabé Di Kartola** — <barnabedikartola@gmail.com>

O motor de ISO é o da [BigLinux](https://github.com/biglinux/iso-profiles),
usado sem modificação; o perfil vem da
[BigCommunity](https://github.com/big-comm/iso-profiles).

### Agradecimentos especiais

- **Alfredo Kojima** — pelo desenvolvimento original do
  [Window Maker](https://www.windowmaker.org/) e pelo legado que inspirou
  este projeto.
- **Philipp Kaeser** — pelo [wlmaker](https://github.com/phkaeser/wlmaker) e
  pelo trabalho de levar a inspiração do Window Maker ao Wayland.
- **Bruno Gonçalves** — pelo [BigLinux](https://www.biglinux.com.br/) e por
  suas contribuições ao ecossistema Linux.
- **Tales A. Mendonça** — pelas contribuições ao desenvolvimento e
  fortalecimento da [BigCommunity](https://communitybig.org).

## 📜 Licença

GPL-3.0 (mesma licença do motor `biglinux/iso-profiles`, do qual os scripts
derivam); ver `LICENSE`.

## 🌎 In English

**build-iso** builds the Big WindowMaker test ISO with the unmodified
BigLinux ISO engine and the `bigcommunity/wmaker` profile, from a local,
unsigned repository assembled from the CI artifacts of the other
repositories, then boots it in QEMU (BIOS and UEFI), installs it with
Calamares and logs in. ISOs are published as pre-releases (Alpha builds, or a named version such as RC 1).
Download the three `.iso.7z` parts and `SHA256SUMS` from
[Releases](https://github.com/big-windowmaker/build-iso/releases), check them,
join them with `7z x …iso.7z.001` and try the ISO in a VM. Maintainers: Rafael Ruscher and
Barnabé Di Kartola. License: GPL-3.0.
