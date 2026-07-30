use strict;

package P4RemoteSync::Client;

use Win32;
use Win32::Process;

use parent 'P4Wrapper';

use constant FIELDS => {
  %{P4Wrapper::FIELDS()},
  'path'   => P4Wrapper::REQUIRED(),
  'client' => P4Wrapper::REQUIRED(),
  'async'  => P4Wrapper::OPTIONAL(),
};

use constant {
  REMOTE_PSEXEC => 'psexec.exe',
  REMOTE_PAEXEC => 'paexec.exe',
};
use constant REMOTE_EXEC => REMOTE_PAEXEC();
my $EXEC_PATH;
my $PERL_PATH;

BEGIN {
  chomp($PERL_PATH = `for %i in (perl.exe) do \@echo %~\$PATH:i`);
  if (REMOTE_EXEC() eq REMOTE_PSEXEC()) {
    chomp($EXEC_PATH = `for %i in (psexec.exe) do \@echo %~\$PATH:i`);
  }
  elsif (REMOTE_EXEC() eq REMOTE_PAEXEC()) {
    use Cwd;
    my $path = Cwd::abs_path(__FILE__);
    my @path = split /[\\\/]+/, $path;
    $path[-1] = REMOTE_EXEC();
    $EXEC_PATH = join '\\', @path;
  }
}


sub contains_path {
  my $self = shift;
  my $path = shift;

  my $P4 = $self->get_p4();
  my $where = $P4->RunWhere($path);
  return scalar @{$where};
}

sub contains_label {
  my $self = shift;
  my $label_name = shift;

  my $label = $self->get_label($label_name);
  if (!$label) {
    $self->add_error('Label not found: '.$label_name);
    return;
  }
  foreach my $view (@{$label->{'View'}}) {
    return 1 if $self->contains_path($view);
  }
  return;
}

sub sync {
  my $self = shift;
  my $filter = shift || {};

  my $label_name = exists $filter->{'label'} ? $filter->{'label'} : '';
  return if $label_name && !$self->contains_label($label_name);

  my $change_root = exists $filter->{'change'} ? $filter->{'change'} : '';
  return if $change_root && !$self->contains_path($change_root);

  my $result;
  $result = $self->_sync_detached($label_name) if $self->{'async'};

  if (!$result) {
    my $client = $self->{'client'};
    $result = $self->_sync_remote($label_name) if $client->{'Host'};
    $result = $self->_sync_local($label_name) if !$result && $client->{'Root'} =~ /^\\\\/;
    $self->_set_version($label_name) if $result;
  }

  return $result;
}

sub _get_writer_file {
  my $self = shift;

  my $writer_bat = $self->{'path'}.'\\cache_writer.bat';
  my $writer_pl = $self->{'path'}.'\\cache_writer.pl';
  if (-e $writer_bat) {
    my @bat_stat = stat($writer_bat);
    my @pl_stat = stat($writer_pl);
    if ($bat_stat[9] < $pl_stat[9]) {
      unlink $writer_bat;
    }
  }
  if (!-e $writer_bat) {
    $self->_run_command('pl2bat '.$writer_pl);
  }
  return $writer_bat;
}

sub _init {
  my $self = shift;

  $self->SUPER::_init();
  my $client_name = $self->{'client'};
  if (ref $client_name eq ref {}) {
    if (exists $client_name->{'client'}) {
      $client_name = $client_name->{'client'};
    }
    elsif (exists $client_name->{'Client'}) {
      $client_name = $client_name->{'Client'};
    }
  }
  my $client = $self->get_client($client_name);
  die 'Client not found: '.$client_name if !$client;
  $self->{'client'} = $client;
  
  my $P4 = $self->get_p4();
  $P4->SetClient($client->{'Client'});
  $P4->SetHost($client->{'Host'});
  if (!$self->{'log'}) {
    my @time = localtime();
    my $time = sprintf "%d%02d%02d", $time[5]+1900, $time[4]+1, $time[3];
    my $path = $self->{'path'}.'/'.$client->{'Host'};
    if (!-d $path) {
      mkdir $path;
    }
    $self->{'log'} = $path.'/sync_'.$time.'.log';
  }

  return;
}

sub _run_command {
  my $self = shift;
  my $command = shift;

  my $error_file = __PACKAGE__.'_'.$$.'.error';
  $error_file =~ s/::/_/g;
  unlink $error_file if -e $error_file;
  $command .= ' 2>'.$error_file;

  my @stdout = `$command`;
  my $result = !$?;
  my @stderr;
  if (-e $error_file) {
    if (open my $errors, '<', $error_file) {
      chomp(@stderr = <$errors>);
      close $errors;
    }
    unlink $error_file;
  }
  return ($result, \@stdout, \@stderr);
}

sub _set_version {
  my $self = shift;
  my $label_name = shift;

  my $P4 = $self->get_p4();
  my $client = $self->{'client'};
  my $at_change = $P4->RunChanges('-m1', '@'.$client->{'Client'})->[0];

  my $result = 1;
  if ($at_change->{'path'} =~ /^\/\/PulseCheck\//) {
    my $writer_file = $self->_get_writer_file();
    my $server = $client->{'Host'};

    my $command = $EXEC_PATH.' \\\\'.$server.' -c -csrc "'.$writer_file.'" cache_writer.bat -u '.$self->{'user'}.' -p '.$self->{'port'}.' -c '.$client->{'Client'};
    $command .= ' -l '.$label_name if $label_name;

    my @cv_entries;

    $self->add_log('Setting version for '.$server, '  Command: '.$command);
    my ($res, $out, $err) = $self->_run_command($command);
    $result = $res;

    foreach my $entry (@{$out}) {
      my ($version, $pass) = split ':', $entry;
      my $status = $pass ? 'passed' : 'failed';

      my $change = $P4->RunDescribe('-s', $version)->[0];
      my $user = $change->{'user'};

      my $cv;
      foreach my $file (@{$change->{'depotFile'}}) {
        if ($file =~ /\/(\d+)\.xml$/i) {
          $cv = $1;
        }
      }
      if ($cv) {
        push @cv_entries, 'CV Entry '.$cv.' '.$status.'ed.';
      }
    }

    if ($result) {
      $self->add_log('Set Version '.$server.' complete.', @cv_entries);
    }
    else {
      $self->add_errors(@{$err});
    }
  }
  return $result;
}


sub _sync_detached {
  my $self = shift;
  my $label_name = shift;

  my $proc;
  my $class = __PACKAGE__;
  my $client = $self->{'client'};
  my $params = "{'client'=>'$client->{'Client'}',";
  foreach my $field (keys %{$self->FIELDS()}) {
    next if $field eq 'async';
    if (my $value = $self->{$field}) {
      next if ref $value;
      $params .= "'$field'=>'$value',";
    }
  }
  $params .= '}';
  my $filter;
  $filter = "{'label'=>'$label_name'}" if $label_name;
  my $command = $PERL_PATH.' -M'.$class.' -E "my $async = '.$class.'->new('.$params.'); $async->sync('.$filter.');"';

  $self->add_log('Forking process for '.$client->{'Client'}.'->sync('.$label_name.')', '  Command: '.$command);
  my $result = Win32::Process::Create($proc, $PERL_PATH, $command, 0, DETACHED_PROCESS(), '.');
  if ($result) {
    $self->add_log('Process forked.');
  }
  else {
    $self->add_errors(Win32::FormatMessage(Win32::GetLastError()));
  }
  return $result;
}

sub _sync_local {
  my $self = shift;
  my $label_name = shift;

  my $client = $self->{'client'};

  my $P4 = $self->get_p4();
  my @params;
  push @params, '@'.$label_name if $label_name;

  $self->add_log('Syncing with p4perl: '.$client->{'Client'}.'->sync('.$label_name.')', '  Command: $P4->RunSync('.join(',',@params).')');

  $P4->RunSync(@params);
  my $result = !$P4->ErrorCount();
  if ($result) {
    $self->add_log('Sync '.$client->{'Client'}.' complete.');
  }
  else {
    $self->add_errors($P4->Errors());
  }
  return $result;
}

sub _sync_remote {
  my $self = shift;
  my $label_name = shift;

  return if !$EXEC_PATH;

  my $client = $self->{'client'};
  my $command = $EXEC_PATH.' \\\\'.$client->{'Host'}.' p4 -u '.$self->{'user'}.' -p '.$self->{'port'}.' -c '.$client->{'Client'}.' sync';
  $command .= ' @'.$label_name if $label_name;

  $self->add_log('Syncing with '.REMOTE_EXEC().': '.$client->{'Client'}.'->sync('.$label_name.')', '  Command: '.$command);

  my ($result, $out, $err) = $self->_run_command($command);

  if ($result) {
    $self->add_log('Sync '.$client->{'Client'}.' complete.');
  }
  else {
    $self->add_errors(@{$err});
  }
  return $result;
}


1;
