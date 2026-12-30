# SPDX-License-Identifier: GPL-3.0-or-later
#
# Big WindowMaker: substitui o installed_login.pm da BigLinux no harness.
# Dois caminhos, conforme a caixa "Entrar automaticamente" do instalador:
#
#   BIGWM_AUTOLOGIN=1  só observa: a sessão gráfica tem de abrir sozinha, sem
#                      nenhuma tecla, pelo serviço PAM wdm-autologin.
#   BIGWM_AUTOLOGIN=0  a tela do wdm aparece, uma senha errada é recusada e a
#                      certa entra. A tela abre na lista de usuários, com o
#                      último (no primeiro boot, o único) já escolhido, e Enter
#                      leva ao campo de senha.
#
# Com outro greeter (BIGLINUX_GREETER), igual ao original da BigLinux.
use Mojo::Base 'basetest';
use testapi;
use atspi;
use biglinux;
use bigwm;
use installed_system;

sub test_flags {
    return {fatal => 1};
}

sub run {
    if (get_var('BIGWM_AUTOLOGIN', 0)) {
        installed_system->assert_desktop;
        save_screenshot;
        bigwm->assert_login_service('wdm-autologin');
        return;
    }

    installed_system->assert_greeter;
    save_screenshot;
    my $wdm = get_var('BIGLINUX_GREETER', '') eq 'wdmLogin';
    if ($wdm) {
        bigwm->assert_no_session;
        bigwm->type_wdm_password('senha-errada');
        # O PAM demora uns 3 s para recusar, e a tela não muda enquanto isso.
        wait_still_screen(stilltime => 8, timeout => 40);
        save_screenshot;
        installed_system->assert_greeter;
        bigwm->assert_no_session;
        # O nome continua escolhido depois da recusa: só a senha de novo.
    }
    type_password(installed_system->test_password);
    send_key 'ret';
    installed_system->assert_desktop;
    bigwm->assert_login_service('wdm') if $wdm;
}

sub post_fail_hook {
    eval { select_console 'sut'; save_screenshot; };
    eval {
        select_console 'user-virtio-terminal';
        biglinux->become_root;
        select_console 'sut';
        atspi->run_command('{ loginctl list-sessions --no-legend; ls -l /etc/wdm /run/wdm; '
              . 'cat /etc/wdm/autologin; sudo -n journalctl -b -u wdm --no-pager; } '
              . '> /tmp/openqa-login-failure.txt 2>&1; true', 60);
        atspi->upload_guest_file('/tmp/openqa-login-failure.txt', 'bigwm-login-failure.txt');
    };
}

1;
