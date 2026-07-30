use strict;

use Data::Dumper;
use DBI;
use File::Copy;
use File::Path;
use Getopt::Std;
use XML::Simple;

use constant {
  DATABASE   => 'DATABASE',
  STANDALONE => 'STANDALONE',
  INTERFACE  => 'INTERFACE',
  WEB        => 'WEB',
};

my $args = {};
getopt('clpru', $args);

my $user = $args->{'u'};
my $port = $args->{'p'};
my $client = $args->{'c'};
my $label = $args->{'l'};
my $rerun = $args->{'r'};

my $DBH = DBI->connect('dbi:ODBC:ibex', undef, undef, {'ChopBlanks'=>1});
exit(1) if !$DBH;

my $ROOT = get_root();
my $SERVER_TYPE = get_server_type();

my $P4 = 'p4 -u '.$user.' -p '.$port.' -c '.$client;

my $FILE = $ROOT.'dev/cache.txt';
my $LOCAL_PATH = get_local_path($label);

if (my $to_version = get_to_version()) {
  if (my $from_version = get_from_version($rerun)) {
    if ($LOCAL_PATH) {
      update_cv($from_version, $to_version);
    }
    update_sp($from_version, $to_version);
    update_war($from_version, $to_version);
  }
  set_version($to_version);
}

sub get_root {
  return '' if !$DBH;
  return $DBH->selectrow_hashref('SELECT root FROM org WHERE site=1')->{'root'};
}

sub get_server_type {
  my $type = STANDALONE();
  if ($ROOT =~ /^[\\\/]+([^\\\/]*)/) {
    my $root_name = uc((split /\./, (gethostbyname($1))[0])[0]);
    my $hostname = uc((split /\./, (gethostbyname('localhost'))[0])[0]);
    my $db_name = uc($DBH->selectrow_hashref('SELECT @@servername AS servername')->{'servername'});
    if ($hostname eq $db_name || $hostname eq $root_name) {
      $type = DATABASE();
    }
    else {
      $type = $ENV{'IBEX_INTERFACE'} ? WEB() : INTERFACE();
    }
  }
  return $type;
}

sub get_change {
  my $version = shift;

  my @change = run_p4_command('describe -s '.$version);
  my $change = {
    'version' => $version,
  };
  foreach my $line (@change) {
    if ($line =~ /^Change/) {
      my @data = split /\s+/, $line;
      $change->{'user'} = (split '@', $data[3])[0];
    }
    elsif ($line =~ /^\.\.\./) {
      my @desc = split /\s+/, $line;
      my $depot_file = $desc[1];
      my $file = (split '/', (split '#', $depot_file)[0])[-1];
      my $local_file = $LOCAL_PATH.'/'.$file;
      run_p4_command('print -o '.$local_file.' '.$depot_file);

      if ($file =~ /^(\d+)\.xml$/i) {
        $change->{'cv'} = $1;
        $change->{'file'} = $local_file;
      }
    }
  }
  return $change;
}

sub get_cv_changes {
  my $from_version = shift;
  my $to_version = shift;

  my @lines = run_p4_command('changes //Updates/cv_entries/dev/...@'.($from_version+1).',@'.$to_version);
  my $changes = {};
  foreach my $line (reverse @lines) {
    my @data = split /\s+/, $line;
    my $version = $data[1];
    my $change = get_change($version);
    $changes->{$change->{'cv'}} = $change;
  }

  my @changes;
  foreach my $cv (sort keys %{$changes}) {
    push @changes, $changes->{$cv};
  }

  return \@changes;
}

sub get_from_version {
  my $version = shift;
  if (!$version && -e $FILE) {
    if (open my $file, '<', $FILE) {
      chomp($version = <$file>);
      close $file;
    }
  }
  return $version;
}

sub get_local_path {
  my $label = shift;
  return if !$label;

  my $local_path = $ROOT.'dev/'.$label;
  rmtree $local_path if -e $local_path;
  mkdir $local_path;

  return $local_path;
}

sub is_db {
  return 1 if $ROOT =~ /^[A-Z]:/i;

  chomp(my $env = `SET COMPUTERNAME`);
  my $host = (split '=', $env)[1];

  return $ROOT =~ /$host/i;
}

sub get_to_version {
  my $version;
  if (my $change = run_p4_command('changes -m1 @'.$client)) {
    my @change = split /\s+/, $change;
    $version = $change[1];
  }
  return $version;
}

sub run_cv_entry {
  my $file = shift;

  my $result = 1;
  my $xml = XMLin($file, 'ForceArray'=>['STATEMENT']);
  if ($xml->{'SQL'} && (
    $SERVER_TYPE eq DATABASE() ||
    $SERVER_TYPE eq STANDALONE()) ) {
    foreach my $sql (@{$xml->{'SQL'}->{'STATEMENT'}}) {
      $result &&= !!$DBH->do($sql);
    }
    $DBH->do('USE ibex');
  }
  if ($xml->{'SCRIPT'}) {
    my $run;
    foreach my $target (split '\|', $xml->{'SCRIPT'}->{'SCRIPTTARGET'}) {
      if ( $target eq 'filesonly'
        || $target eq 'web'
        || ($SERVER_TYPE eq INTERFACE() && $target eq 'interface')
        || ($SERVER_TYPE eq DATABASE() && ($target eq 'database' || $target eq 'databaseonly' || $target eq 'both')) ) {
        $run = 1;
      }
    }
    if ($run) {
      my $script = $LOCAL_PATH.'/'.$xml->{'SCRIPT'}->{'content'}.'.txt';
      `perl $script`;
      $result &&= !$?;
    }
  }
  return $result;
}

sub update_org {
  my $new_cv = shift;

  my $result = 1;
  my $org_cv = $DBH->selectrow_hashref('SELECT version FROM org')->{'version'};
  if ($new_cv > $org_cv) {
    $result = !!$DBH->do('UPDATE org SET version=?', undef, $new_cv);
  }
  return $result;
}

sub run_p4_command {
  my $command = shift;
  return `$P4 $command`;
}

sub set_version {
  my $version = shift;

  if (open my $file, '>', $FILE) {
    print $file $version;
    close $file;
    return 1;
  }
  return;
}

sub update_cv {
  my $from_version = shift;
  my $to_version = shift;

  my $new_cv;
  my $changes = get_cv_changes($from_version, $to_version);
  foreach my $change (@{$changes}) {
    my $result = run_cv_entry($change->{'file'});
    print "$change->{'version'}:$result\n";
    $new_cv = $change->{'cv'};
  }
  update_org($new_cv);
  return;
}

sub update_sp {
  my $from_version = shift;
  my $to_version = shift;

  my $result = 1;
  my @changes = run_p4_command('changes //PulseCheck/Edelweiss/sql/...@'.($from_version+1).',@'.$to_version);
  if (@changes) {
    my @lines = run_p4_command('where //PulseCheck/Edelweiss/sql');
    my @data = split /\s+/, $lines[0];
    my $path = $data[-1];
    `perl -I $path $path/install_db_objects.ibx -s $path`;
    $result &&= !$?;
  }
  return $result;
}

sub update_war {
  my $from_version = shift;
  my $to_version = shift;

  my @changes = run_p4_command('changes //PulseCheck/Edelweiss/pcng/deploy/pcng.war@'.($from_version+1).',@'.$to_version);
  if (@changes) {
    my @lines = run_p4_command('where //PulseCheck/Edelweiss/pcng/deploy/pcng.war');
    my @data = split /\s+/, $lines[0];
    my $war_file = $data[-1];
    my $details = `sc qc Tomcat7`;
    my $webapps;
    foreach my $prop (split "\n", $details) {
      if ($prop =~ /BINARY_PATH_NAME\s+:\s+(\S*)\\bin\\tomcat7.exe/) {
        $webapps = $1.'\webapps';
        last;
      }
    }
    return if !$webapps || !-e $webapps || !-e $war_file;
    `net stop Tomcat7`;
    rmtree($webapps.'\pcng');
    unlink $webapps.'\pcng.war';
    copy($war_file, $webapps.'\pcng.war');
    my $start = `net start Tomcat7`;
    return if $start !~ /service was started successfully/;
  }
  return 1;
}
