# SPDX-License-Identifier: GPL-2.0-or-later
#
# Big WindowMaker: atualização do sistema instalado.
#
# Como root, no sistema que o Calamares instalou: pacman -Syu com os
# repositórios configurados pelo instalador, instalação e remoção de um pacote
# de teste e conferência dos arquivos dos pacotes do Big WindowMaker
# (pacman -Qkk). Depois reinicia; o módulo seguinte (bigwm_wayland_session)
# faz o login no sistema já atualizado.
#
# A saída completa vai para ulogs/bigwm-update.txt. Falha do pacman reprova o
# módulo: atualizar é parte do que o sistema instalado precisa fazer.
use Mojo::Base 'basetest';
use testapi;
use atspi;
use biglinux;
use bigwm;
use installed_system;

sub test_flags {
    return {fatal => 0};
}

sub as_root {
    my ($command, $timeout) = @_;
    select_console 'user-virtio-terminal';
    biglinux->become_root or die 'sem root no console serial';
    select_console 'sut';
    return atspi->run_command("sudo -n sh -c '$command'", $timeout // 60);
}

sub run {
    my $log = '/tmp/openqa-bigwm-update.txt';
    my %result;

    # O sistema instalado precisa dos repositórios da BigCommunity e da
    # BigLinux (a edição já saiu só com [biglinux-priority] e os da Manjaro:
    # sem atualizações nem programas deles no pamac).
    $result{repositorios} = as_root(
        "pacman-conf --repo-list >$log 2>&1; "
          . 'for r in big-wm biglinux-priority community-stable community-extra biglinux-stable biglinux-extra; do '
          . "grep -qx \"\$r\" $log || exit 1; done", 60);
    # Repositório assinado [big-wm] (big-windowmaker/repo): o primeiro da lista,
    # e a chave dele populada pelo Calamares (big-wm-keyring) com confiança.
    $result{big_wm_primeiro} = as_root(
        "test \"\$(pacman-conf --repo-list | head -n1)\" = big-wm", 60);
    $result{chave_big_wm} = as_root(
        "pacman-key --list-keys 2F36D64F633BBA80052F48934AF5FC2961C2E4AF >>$log 2>&1", 60);
    $result{sincronizar} = as_root("pacman -Syu --noconfirm >>$log 2>&1", 2400);
    # O windowmaker vem do [big-wm], com a época (sem ela o do extra parecia
    # mais novo e o pamac trocava o pacote).
    $result{windowmaker_big_wm} = as_root(
        "pacman -Q windowmaker | grep -q \" 1:\" && pacman -Sl big-wm | grep -q \"^big-wm windowmaker \"", 60);
    $result{instalar} = as_root("pacman -S --noconfirm xorg-xeyes >>$log 2>&1", 600);
    $result{remover} = as_root("pacman -Rns --noconfirm xorg-xeyes >>$log 2>&1", 300);
    # pacman -Qkk dos pacotes do Big WindowMaker. Alterações em
    # /usr/share/applications/*.desktop são esperadas: no primeiro boot o
    # big-first-boot da BigLinux roda render-menu-options.sh, que acrescenta a
    # ação "Software Render" a todo .desktop. Qualquer outro arquivo alterado
    # reprova.
    my $qkk = '/tmp/openqa-bigwm-qkk.txt';
    as_root("LC_ALL=C pacman -Qkk big-wm-session big-wm-themes big-wm-wayland windowmaker wlmaker >$qkk 2>&1; "
          . "cat $qkk >>$log", 300);
    $result{integridade} = as_root(
        "! grep -E \"^warning: \" $qkk | grep -v -E \" /usr/share/applications/[^ ]+[.]desktop \"", 60);
    as_root("{ echo; echo \"### pacman -Q (Big WindowMaker)\"; pacman -Q big-wm-session big-wm-themes big-wm-wayland windowmaker wlmaker; } >>$log 2>&1", 60);
    as_root("chmod 644 $log", 30);
    atspi->upload_guest_file($log, 'bigwm-update.txt');

    my $summary = join "\n", map { "$_=" . ($result{$_} // 'sem resposta') } sort keys %result;
    record_info 'Atualização', $summary;
    my @failed = grep { !defined $result{$_} || $result{$_} != 0 } sort keys %result;
    die "falhou: @failed (ver ulogs/bigwm-update.txt)" if @failed;

    # Reinício: o próximo módulo entra no sistema atualizado.
    select_console 'user-virtio-terminal';
    type_string "sudo -n systemctl reboot\n";
    reset_consoles;
    select_console 'user-virtio-terminal';
    select_console 'sut';
    my $boot = atspi->run_command_until('systemctl is-active graphical.target >/dev/null && '
          . '[ -z "$(systemctl --failed --no-legend)" ]', 300);
    die 'depois da atualização o sistema não chegou ao graphical.target sem unidades com falha'
      unless defined $boot && $boot == 0;
    record_info 'Reinício', 'graphical.target ativo e nenhuma unidade com falha depois da atualização';
    if (get_var('BIGWM_AUTOLOGIN', 0)) {
        installed_system->assert_desktop;
        bigwm->assert_login_service('wdm-autologin');
    }
}

sub post_fail_hook {
    eval { select_console 'sut'; save_screenshot; };
}

1;
