# SPDX-License-Identifier: GPL-2.0-or-later
#
# Big WindowMaker: verificações da sessão Window Maker (live e instalada).
#
# Parte do overlay do build-iso sobre o harness openQA da BigLinux
# (biglinux/iso-profiles, openqa/). Usa só a API pública daquele harness:
# atspi->run_command (console serial do usuário da sessão), launch_command e
# cleanup (janela acessível de um processo lançado na sessão gráfica).
package bigwm;

use Mojo::Base -strict;
use testapi;
use atspi;
use guest_shell qw(marker_format shell_quote);

# Dockapps obrigatórios com AutoLaunch = YES no WMState padrão (big-wm,
# data/GNUstep/Defaults/WMState). O relógio é o Relógio e Calendário, que
# o big-wm-dock-clock põe no lugar do wmclock; seu nome passa dos 15
# caracteres que o pgrep -x compara, então ele é procurado pela linha de
# comando. O volume (wmpulsemixer no Dock padrão desde 11/2026; o wmix
# antes) é verificado separadamente porque só é exigido quando o convidado
# expõe algum controle de áudio.
our @DOCKAPPS = qw(wmsystemtray wmcpuload wmmemload wmnet);

# Lê uma linha "chave=valor;..." impressa pelo convidado. O marcador é
# impresso com printf e escapes octais, então o eco do comando digitado não
# satisfaz a espera (ver guest_shell::marker_format).
sub _probe {
    my ($marker, $script, $timeout) = @_;
    select_console 'user-virtio-terminal';
    my $format = marker_format($marker);
    type_string "$script; printf '${format}%s${format}\\n' \"\$bwm_out\"\n";
    my $answer = wait_serial(qr/\Q$marker\E(.*?)\Q$marker\E/, timeout => $timeout // 60);
    select_console 'sut';
    die "a sonda $marker não respondeu" unless defined $answer;
    my ($fields) = $answer =~ /\Q$marker\E(.*?)\Q$marker\E/;
    my %result = map { split /=/, $_, 2 } grep { /=/ } split /;/, $fields;
    return \%result;
}

# Confere a sessão Window Maker do usuário do console serial:
#   - wmaker do usuário em execução, iniciado pelo wrapper startbigwm
#     (sessão big-wm, não o wmaker.desktop genérico);
#   - big-wm-session.target e graphical-session.target ativos no systemd --user;
#   - cada dockapp obrigatório em execução e, quando há mixer de áudio, o de
#     volume (wmpulsemixer ou wmix);
#   - XDG_CURRENT_DESKTOP=WindowMaker no ambiente do systemd --user.
# $context aparece nas mensagens ("live" ou "instalado").
sub assert_session {
    my ($class, $context) = @_;
    my $dockapps = join ' ', @DOCKAPPS;
    my $script = join ' ',
      'bwm_uid=$(id -u);',
      # Espera até 120 s pelo wmaker: logo depois do login a sessão ainda sobe.
      'bwm_i=0; while [ $bwm_i -lt 120 ] && ! pgrep -u "$bwm_uid" -x wmaker >/dev/null; do sleep 1; bwm_i=$((bwm_i+1)); done;',
      # Dá tempo ao AutoLaunch do Dock.
      'sleep 10;',
      'bwm_yes() { "$@" >/dev/null 2>&1 && echo 1 || echo 0; };',
      'bwm_out="wmaker=$(bwm_yes pgrep -u "$bwm_uid" -x wmaker)";',
      'bwm_out="$bwm_out;startbigwm=$(bwm_yes pgrep -u "$bwm_uid" -f /usr/bin/startbigwm)";',
      'bwm_out="$bwm_out;target=$(systemctl --user is-active big-wm-session.target 2>/dev/null)";',
      'bwm_out="$bwm_out;graphical=$(systemctl --user is-active graphical-session.target 2>/dev/null)";',
      'bwm_out="$bwm_out;desktop=$(systemctl --user show-environment 2>/dev/null | sed -n s/^XDG_CURRENT_DESKTOP=//p)";',
      'bwm_vol() { pgrep -u "$bwm_uid" -x wmpulsemixer >/dev/null || pgrep -u "$bwm_uid" -x wmix >/dev/null; };',
      # O dispositivo HDA virtual pode aparecer sem controles em alguns boots
      # UEFI. Nessa condição o dockapp de volume não é exigido.
      'if command -v amixer >/dev/null 2>&1 && timeout 5 amixer -D default scontrols 2>/dev/null | grep -q .; then bwm_audio=ready; else bwm_audio=unavailable; fi;',
      'if [ "$bwm_audio" = ready ]; then bwm_i=0; while [ $bwm_i -lt 20 ] && ! bwm_vol; do sleep 0.5; bwm_i=$((bwm_i+1)); done; fi;',
      'bwm_out="$bwm_out;volume=$(bwm_yes bwm_vol)";',
      'bwm_out="$bwm_out;audio=$bwm_audio";',
      'bwm_missing=; for bwm_app in ' . $dockapps . '; do pgrep -u "$bwm_uid" -x "$bwm_app" >/dev/null || bwm_missing="$bwm_missing,$bwm_app"; done;',
      'pgrep -u "$bwm_uid" -f "(^|/)big-wm-clock-calendar( |\$)" >/dev/null || bwm_missing="$bwm_missing,big-wm-clock-calendar";',
      'bwm_out="$bwm_out;missing=${bwm_missing#,}";',
      # Evidência para o relatório: processos gráficos do usuário.
      'ps -u "$bwm_uid" -o pid=,args= > /tmp/openqa-bigwm-processes.txt 2>&1';
    my $result = _probe('__BWM_SESSION__', $script, 240);
    atspi->upload_guest_file('/tmp/openqa-bigwm-processes.txt', "bigwm-processes-$context.txt");
    record_info "Sessão $context", join("\n", map { "$_=" . ($result->{$_} // '') } sort keys %$result);
    save_screenshot;

    die "Window Maker ($context): nenhum processo wmaker do usuário"
      unless ($result->{wmaker} // 0) == 1;
    die "Window Maker ($context): a sessão não foi iniciada por startbigwm (sessão big-wm)"
      unless ($result->{startbigwm} // 0) == 1;
    die "Window Maker ($context): big-wm-session.target está '" . ($result->{target} // '') . "'"
      unless ($result->{target} // '') eq 'active';
    die "Window Maker ($context): graphical-session.target está '" . ($result->{graphical} // '') . "'"
      unless ($result->{graphical} // '') eq 'active';
    die "Window Maker ($context): XDG_CURRENT_DESKTOP do systemd --user é '" . ($result->{desktop} // '') . "'"
      unless ($result->{desktop} // '') eq 'WindowMaker';
    die "Window Maker ($context): dockapps ausentes: $result->{missing}"
      if length($result->{missing} // '');
    die "Window Maker ($context): dockapp de volume (wmpulsemixer ou wmix) ausente embora o mixer de áudio esteja disponível"
      if ($result->{audio} // '') eq 'ready' && ($result->{volume} // 0) != 1;
    record_info 'volume condicional', 'Sem controles no mixer de áudio; o dockapp de volume não é exigido neste boot'
      if ($result->{audio} // '') eq 'unavailable' && ($result->{volume} // 0) != 1;
    return $result;
}

# Na tela do wdm: Enter leva da lista de usuários ao campo de senha. O wdm só
# aceita teclas depois de desenhado, por isso espera a tela mudar em vez de um
# tempo fixo (com 2 s, no UEFI a senha era digitada antes de o campo existir).
sub type_wdm_password {
    my ($class, $password) = @_;
    wait_still_screen(stilltime => 2, timeout => 30);
    die 'wdm: o Enter na lista de usuários não abriu o campo de senha'
      unless wait_screen_change(sub { send_key 'ret' }, 20);
    wait_still_screen(stilltime => 1, timeout => 15);
    save_screenshot;
    type_password($password);
    send_key 'ret';
}

# Serviço PAM da sessão gráfica do usuário do console serial, pelo logind.
sub assert_login_service {
    my ($class, $expected) = @_;
    my $result = _probe('__BWM_LOGIN__', join(' ',
          'bwm_s=$(loginctl show-user "$(id -un)" -p Display --value);',
          'bwm_out=$(loginctl show-session "$bwm_s" -p Service -p Type -p State -p Seat | tr "\\n" ";")'), 60);
    record_info 'Sessão gráfica', join("\n", map { "$_=$result->{$_}" } sort keys %$result);
    die "a sessão gráfica veio do serviço PAM '" . ($result->{Service} // '') . "', esperado '$expected'"
      unless ($result->{Service} // '') eq $expected;
    die 'a sessão gráfica não está ativa no seat0'
      unless ($result->{State} // '') eq 'active' && ($result->{Seat} // '') eq 'seat0';
    return $result;
}

# Nenhuma sessão gráfica do usuário (a tela de login é que está à mostra).
sub assert_no_session {
    my ($class) = @_;
    my $status = atspi->run_command('! pgrep -u "$(id -u)" -x "wmaker|wlmaker" >/dev/null', 30);
    die 'há uma sessão gráfica aberta sem a senha' unless defined $status && $status == 0;
}

# Abre um programa na sessão gráfica (pelo supervisor do harness, com o
# ambiente do systemd --user) e exige uma janela acessível do próprio processo.
# Fecha depois com o cleanup do harness: aqui só interessa provar que a
# sessão abre janelas, não o contrato de fechamento do aplicativo.
sub assert_launches {
    my ($class, $label, $command, $timeout) = @_;
    atspi->reset_baseline;
    my (undef, $opened, undef, undef, $status_path) =
      atspi->launch_command($command, '', $timeout // 90, 'process-tree');
    save_screenshot;
    my $ok = ref $opened eq 'HASH' && ($opened->{status} // '') eq 'passed';
    my $error = $ok ? '' : ($opened->{error} // 'sem resposta');
    eval { atspi->abort_launch($status_path) } if !$ok && defined $status_path;
    eval { atspi->cleanup(30) };
    die "$label não abriu uma janela acessível: $error" unless $ok;
    atspi->record_guest_info($label, 'janela acessível: ' . ($opened->{window} // $opened->{name} // '?'));
    return $opened;
}

# A instalação automática promete Btrfs com subvolumes; um nome que o Calamares
# não reconhece vira ext4 sem erro nenhum na tela.
sub assert_btrfs_root {
    my $status = atspi->run_command('findmnt -nro FSTYPE,FSROOT / | grep -qx "btrfs /@" '
          . '&& findmnt -nro FSTYPE,FSROOT /home | grep -qx "btrfs /@home"', 30);
    die 'a raiz instalada não é Btrfs com os subvolumes @ e @home'
      unless defined $status && $status == 0;
}

1;
