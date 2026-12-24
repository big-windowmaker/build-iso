#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# run-engine.sh - executa o motor de ISO da BigLinux (biglinux/iso-profiles,
# build-iso/build-iso.sh) com o repositório local [bigwm-local] injetado.
#
# Roda como root dentro do contêiner privilegiado de build. Variáveis:
#   ENGINE_DIR        checkout do biglinux/iso-profiles (fixado por SHA)
#   BIGWM_LOCAL_REPO  diretório absoluto do repositório local (bigwm-local.db)
#   + o contrato de ambiente do motor (EDITION, KERNEL, PROFILES_ROOT,
#     DISTRONAME, BIGCOMMUNITY_BRANCH, WORK_PATH...; ver build-iso/README.md
#     do motor).
#
# Por que não basta editar os arquivos antes de chamar o motor:
#
#   O buildiso monta os chroots com /usr/share/manjaro-tools/pacman-<arch>.conf
#   (pacman-multilib.conf em x86_64). Esses arquivos pertencem ao pacote
#   manjaro-tools-base-git, que o próprio motor atualiza/instala em
#   prepare_host (pacman -Syu; pacman -S --needed manjaro-tools-*): uma
#   atualização do pacote substitui os arquivos e apaga a injeção. Depois,
#   configure_build_repos anexa [biglinux-priority] (antes de [core]) e as
#   seções community-*/biglinux-*. Nada mais reescreve esses arquivos até o
#   buildiso, que os lê em load_profile (get_pacman_conf) e os passa ao
#   mkchroot/basestrap (-C).
#
#   Por isso a injeção acontece imediatamente antes do buildiso: este script
#   carrega o motor com `source` (interface que o próprio motor suporta, é
#   como os testes dele o usam), embrulha a etapa run_build e chama o main()
#   original do motor, sem reimplementar a ordem das etapas.
#
#   O repositório file:// é lido pelo pacman do contêiner (basestrap usa
#   pacman --root no chroot), não de dentro do chroot. O único pacman que roda
#   dentro de um chroot (copy_from_cache, imagem mhwd) usa o pacman.conf do
#   perfil, que não recebe [bigwm-local]; por isso a ISO final também não
#   carrega o repositório local (o pacman.conf instalado é o do perfil).
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
engine="${ENGINE_DIR:?ENGINE_DIR não definido}/build-iso/build-iso.sh"
local_repo="${BIGWM_LOCAL_REPO:?BIGWM_LOCAL_REPO não definido}"

[[ -f "$engine" ]] || { echo "run-engine.sh: motor não encontrado: $engine" >&2; exit 1; }

# shellcheck source=/dev/null
source "$engine"

# O motor foi carregado com set -euo pipefail e define msg/die.
for fn in main read_inputs collect_output run_build configure_build_repos configure_profile append_installed_repos prepare_host; do
    declare -F "$fn" >/dev/null || die "o motor não define $fn(): versão incompatível com run-engine.sh"
done

# A injeção depende de run_build vir depois de prepare_host e
# configure_build_repos. Se uma atualização do motor mudar isso, falhar aqui,
# em segundos, e não com um build de horas sem o repositório local.
main_body=$(declare -f main)
order=$(grep -o -E '\b(prepare_host|configure_build_repos|run_build)\b' <<<"$main_body" | paste -sd' ' -)
[[ "$order" == "prepare_host configure_build_repos run_build" ]] \
    || die "ordem inesperada das etapas em main() do motor: '$order'"

# configure_profile (embrulhado abaixo) precisa vir antes de run_build.
order=$(grep -o -E '\b(configure_profile|run_build)\b' <<<"$main_body" | paste -sd' ' -)
[[ "$order" == "configure_profile run_build" ]] \
    || die "ordem inesperada de configure_profile/run_build em main() do motor: '$order'"

# read_inputs (que define o VOL_ID) antes de tudo; collect_output (que dá
# nome à ISO) depois do run_build.
order=$(grep -o -E '\b(read_inputs|configure_profile|run_build|collect_output)\b' <<<"$main_body" | paste -sd' ' -)
[[ "$order" == "read_inputs configure_profile run_build collect_output" ]] \
    || die "ordem inesperada de read_inputs/collect_output em main() do motor: '$order'"

eval "bigwm_engine_$(declare -f run_build)"

# O nome da edição na ISO. O motor monta o rótulo do volume e o nome do arquivo
# a partir do DISTRONAME ("BIGCOMMUNITY_LIVE_WMAKER", "bigcommunity_wmaker_
# ...iso"), que continua bigcommunity: é a estrutura dos perfis e dos
# repositórios. O sistema se chama Big WindowMaker, e o rótulo (o nome do
# pendrive no gerenciador de arquivos) e o arquivo publicado passam a dizer isso.
#
# O VOL_ID é a única fonte do rótulo no motor: label do profile.conf, misolabel
# do kernels.cfg e iso_label do manjaro-tools, todos gravados depois de
# read_inputs. Trocá-lo logo ali mantém os três iguais, sem o que a live não
# acharia o próprio pendrive.
BIGWM_VOL_ID=BIG_WINDOWMAKER_LIVE
eval "bigwm_engine_$(declare -f read_inputs)"
read_inputs() {
    bigwm_engine_read_inputs "$@"
    # shellcheck disable=SC2034 # lido pelas etapas do motor
    VOL_ID=$BIGWM_VOL_ID
}

# bigcommunity_TESTING_wmaker_2026-11-03_k618.iso -> big-windowmaker_TESTING_
# 2026-11-03_k618.iso (o "wmaker" sobra: a edição já está no nome).
eval "bigwm_engine_$(declare -f collect_output)"
collect_output() {
    bigwm_engine_collect_output "$@"
    local name=${ISO_BASENAME/#"${DISTRONAME}_"/big-windowmaker_}
    name=${name/"_${EDITION}_"/_}
    [[ "$name" != "$ISO_BASENAME" ]] || return 0
    msg "big-windowmaker: ISO publicada como $name"
    mv -f "$WORK_PATH/$ISO_BASENAME" "$WORK_PATH/$name"
    if [[ -e "$WORK_PATH/$ISO_BASENAME.pkgs" ]]; then
        mv -f "$WORK_PATH/$ISO_BASENAME.pkgs" "$WORK_PATH/$name.pkgs"
    fi
    ISO_BASENAME=$name
}

# O motor grava os repositórios do sistema instalado (community-*, biglinux-*
# e o ramo) em shared/pacman.conf, que as edições usam por link. A edição
# wmaker tem um pacman.conf próprio (IgnorePkg = windowmaker, ver o arquivo),
# que o motor não conhece: o sistema instalado saía só com [biglinux-priority]
# e os repositórios da Manjaro, sem BigCommunity nem BigLinux (pamac sem
# atualizações nem programas deles). O arquivo da edição é refeito a partir do
# shared/pacman.conf, com as linhas IgnorePkg ativas da edição no [options].
#
# Logo depois de o motor gravar os repositórios no shared/pacman.conf
# (append_installed_repos), ainda dentro do configure_profile: num build
# testing o motor chama em seguida o set-biglinux-branch.sh, que exige o
# [biglinux-stable] no pacman.conf da edição ("no [biglinux-stable] section
# to insert above", 2026-11-03). E de novo no fim do configure_profile, para
# levar o que o motor ainda mudar no shared/pacman.conf.
cp_body=$(declare -f configure_profile)
order=$(grep -o -E '\b(append_installed_repos|set-biglinux-branch\.sh)\b' <<<"$cp_body" | paste -sd' ' -)
[[ "$order" == "append_installed_repos set-biglinux-branch.sh" ]] \
    || die "ordem inesperada de append_installed_repos/set-biglinux-branch.sh em configure_profile() do motor: '$order'"

eval "bigwm_engine_$(declare -f configure_profile)"
eval "bigwm_engine_$(declare -f append_installed_repos)"

append_installed_repos() {
    bigwm_engine_append_installed_repos "$@"
    [[ "$1" != "$PROFILES_ROOT/shared/pacman.conf" ]] || bigwm_edition_pacman_conf
}

configure_profile() {
    bigwm_engine_configure_profile "$@"
    bigwm_edition_pacman_conf
}

bigwm_edition_pacman_conf() {
    local shared="$PROFILES_ROOT/shared/pacman.conf"
    local own="$PROFILES_ROOT/$DISTRONAME/$EDITION/root-overlay/etc/pacman.conf"
    [[ -f "$own" && ! -L "$own" && -f "$shared" ]] || return 0
    msg "big-windowmaker: repositórios do shared/pacman.conf no pacman.conf da edição"
    local ignore bigwm merged
    ignore=$(grep -E '^[[:space:]]*IgnorePkg[[:space:]]*=' "$own" || true)
    # O repositório assinado [big-wm] da edição (com o comentário logo acima)
    # vem antes de todos os do shared: para um nome que existe nos dois (o
    # windowmaker também está no extra), o pacman usa o primeiro. Sem isto o
    # sistema instalado saía sem o [big-wm] (openQA bigwm_update, r66).
    bigwm=$(awk '
        /^\[big-wm\]$/ { inblock = 1; printf "%s", buf }
        inblock && /^[[:space:]]*$/ { exit }
        inblock { print; next }
        /^#/ { buf = buf $0 "\n"; next }
        { buf = "" }' "$own")
    merged=$(mktemp)
    # Os comentários logo acima do primeiro repositório ficam com ele: o
    # [big-wm] entra antes deles.
    awk -v ignore="$ignore" -v bigwm="$bigwm" '
        function flush() { printf "%s", buf; buf = "" }
        /^\[options\]/ { opts = 1 }
        opts && !done && (/^#?IgnorePkg/ || /^\[/ && !/^\[options\]/) {
            flush()
            if (ignore != "") print ignore
            done = 1
        }
        /^\[/ && !/^\[options\]/ {
            opts = 0
            if (bigwm != "" && !repo) { print bigwm; print "" }
            repo = 1
        }
        /^#/ && !repo { buf = buf $0 "\n"; next }
        { flush(); print }
        END { flush() }' "$shared" >"$merged"
    cat "$merged" >"$own"
    rm -f "$merged"
    local section
    for section in community-stable community-extra biglinux-stable biglinux-extra; do
        assert_present "^\\[$section\\]" "$own"
    done
    [[ -z "$ignore" ]] || assert_present '^[[:space:]]*IgnorePkg[[:space:]]*=' "$own"
    if [[ -n "$bigwm" ]]; then
        [[ "$(grep -m1 -E '^\[[^]]+\]' < <(grep -v '^\[options\]' "$own"))" == "[big-wm]" ]] \
            || die "big-windowmaker: o [big-wm] não ficou como o primeiro repositório em $own"
    fi
}

run_build() {
    msg "big-windowmaker: injetando [bigwm-local] nas configurações do buildiso"
    bash "$here/inject-local-repo.sh" "$local_repo" \
        /usr/share/manjaro-tools/pacman-default.conf \
        /usr/share/manjaro-tools/pacman-multilib.conf
    bash "$here/preflight-local-repo.sh" "$local_repo" \
        /usr/share/manjaro-tools/pacman-multilib.conf
    bigwm_trust_repo_key
    bigwm_engine_run_build "$@"
}

# O pacman que roda dentro do chroot da imagem mhwd usa o pacman.conf da
# edição, que tem o [big-wm] assinado (SigLevel = Required). O basestrap copia
# para os chroots o chaveiro do contêiner, que não conhecia a chave: "big-wm:
# key ... is unknown" e make_image_mhwd falhava (r66, run 45827709755). O
# big-wm-keyring do [bigwm-local] instala e popula a chave no contêiner antes
# de qualquer chroot existir.
BIGWM_REPO_KEY=2F36D64F633BBA80052F48934AF5FC2961C2E4AF
bigwm_trust_repo_key() {
    local keyring=()
    mapfile -t keyring < <(find "$local_repo" -maxdepth 1 -name 'big-wm-keyring-*.pkg.tar.zst')
    ((${#keyring[@]} == 1)) || die "big-windowmaker: esperado um big-wm-keyring em $local_repo, achei ${#keyring[@]}"
    msg "big-windowmaker: chave do [big-wm] no chaveiro do contêiner (os chroots copiam este chaveiro)"
    pacman -U --noconfirm --needed "${keyring[0]}"
    pacman-key --list-keys "$BIGWM_REPO_KEY" >/dev/null \
        || die "big-windowmaker: a chave $BIGWM_REPO_KEY não entrou no chaveiro do contêiner"
}

main "$@"
