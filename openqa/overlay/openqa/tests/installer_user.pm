# SPDX-License-Identifier: GPL-2.0-or-later
#
# Big WindowMaker: substitui o installer_user.pm da BigLinux no harness.
# Mesmo teste (apagar disco -> conta -> resumo), com a caixa "Entrar
# automaticamente", que começa desmarcada: marca, vai ao resumo, volta (a
# escolha tem de continuar) e troca o nome da conta. Depois:
#
#   BIGWM_AUTOLOGIN=1  deixa a caixa marcada: a sessão que abre sozinha tem de
#                      ser a da conta com o nome novo;
#   BIGWM_AUTOLOGIN=0  desmarca.
use Mojo::Base 'basetest';
use utf8;
use testapi;
use atspi;
use calamares;

my @AUTOLOGIN = ('Log in automatically', 'Entrar automaticamente');
my @BACK = ('Back', 'Voltar', 'Anterior');
my @REVIEW = ('Review', 'Revisão');
my @OFF = (
    'Automatic login is off: the password is asked when the computer starts.',
    'A entrada automática está desativada: a senha é pedida quando o computador inicia.');

sub test_flags {
    return {fatal => 1};
}

sub autologin_checked {
    my $box = atspi->assert_widget('check box', \@AUTOLOGIN, 60, calamares->scope);
    return $box->{widget}{checked} ? 1 : 0;
}

sub set_autologin {
    my ($wanted) = @_;
    return if autologin_checked() == $wanted;
    atspi->activate_widget('check box', \@AUTOLOGIN, 60, calamares->scope);
    die 'a caixa "Entrar automaticamente" não mudou com o teclado'
      unless autologin_checked() == $wanted;
}

sub fill_account {
    my ($full_name, $login) = @_;
    # O nome completo preenche o login e o computador, e ao voltar do resumo
    # as senhas continuam digitadas: cada campo é selecionado antes.
    atspi->focus_widget('text|entry', ['Your name', 'Seu nome'], 60, calamares->scope);
    for my $value ($full_name, $login, calamares->test_hostname) {
        send_key 'ctrl-a';
        type_string $value;
        send_key 'tab';
    }
    send_key 'ctrl-a';
    type_password(calamares->test_password);
    send_key 'tab';
    send_key 'ctrl-a';
    type_password(calamares->test_password);
}

sub open_summary {
    my ($full_name, $login, $autologin) = @_;
    my $ready = atspi->wait_widget($calamares::BUTTON_ROLES, \@calamares::NEXT, 60, calamares->scope);
    die 'o Calamares não aceitou os dados da conta'
      unless ref $ready eq 'HASH' && $ready->{status} eq 'passed';
    calamares->click_action(\@calamares::NEXT);
    calamares->assert_page('summary-page', 90);
    save_screenshot;
    return unless defined $autologin;
    # O cartão da conta fica no fim da lista e só diz algo do login automático
    # quando está desligado (ligado, o aviso fica fora dela).
    atspi->focus_widget('list', \@REVIEW, 60, calamares->scope);
    send_key 'down' for 1 .. 40;
    wait_still_screen(stilltime => 1, timeout => 15);
    save_screenshot;
    my $account = "$full_name ($login)";
    atspi->assert_widget('label', $autologin ? [$account] : [map { "$account $_" } @OFF], 30, calamares->scope);
}

sub run {
    calamares->assert_page('partitions-page', 60);
    atspi->activate_widget('radio button', ['Erase disk', 'Apagar disco'], 60, calamares->scope);
    my $erase = atspi->wait_widget('radio button', ['Erase disk', 'Apagar disco'], 60, calamares->scope);
    die 'o instalador não selecionou "Apagar disco"'
      unless ref $erase eq 'HASH' && $erase->{status} eq 'passed' && $erase->{widget}{checked};
    calamares->click_action(\@calamares::NEXT);
    calamares->assert_page('users-page', 90);

    # Outras edições não têm o login automático do wdm.
    my $autologin = get_var('BIGWM_AUTOLOGIN');
    if (defined $autologin) {
        die '"Entrar automaticamente" começou marcada' if autologin_checked();
        my @provisional = ('Conta Provisoria', 'provisoria');
        fill_account(@provisional);
        set_autologin(1);
        save_screenshot;
        open_summary(@provisional, 1);
        calamares->click_action(\@BACK);
        calamares->assert_page('users-page', 90);
        die 'a escolha do login automático se perdeu ao voltar do resumo'
          unless autologin_checked();
        wait_still_screen(stilltime => 2, timeout => 20);
    }

    # Desmarcar vem depois de trocar a conta: a partir da senha a caixa fica a
    # poucos Tab. Desde os botões, o AT-SPI mostra o mesmo widget genérico para
    # vários campos seguidos, e o harness toma isso por um ciclo de foco.
    my @account = ('BigLinux openQA', calamares->test_user);
    fill_account(@account);
    set_autologin($autologin ? 1 : 0) if defined $autologin;
    save_screenshot;
    open_summary(@account, $autologin);
}

sub post_fail_hook {
    eval { calamares->collect_launch_failure_evidence };
    eval { select_console 'sut'; save_screenshot; };
}

1;
