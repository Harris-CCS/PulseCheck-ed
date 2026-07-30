use strict;

use Cwd;
use JSON;
use MIME::Base64;
use P4;
use REST::Client;

use constant {
  P4_USER   => 'edpctasks',
  P4_SERVER => 'ROSS-PERFORCE',
  P4_PORT   => '1666',
  P4_STREAM => '//PulseCheck/5.2_Kona',

  VSS_PATH => '//picischi-public/sourcesafe_repo$/win32/ss.exe',
  VSS_CORE => '$/Ibex Root 5.2',
  VSS_PIE  => '$/TouchPoint ED/PIE',

  JIRA_HOST => 'http://ross-jira/rest/api/2',
  JIRA_USER => 'test',
  JIRA_PASS => '$test123',
  JIRA_PROJECT => 'PC',
};

use constant JIRA_HEADER => {
  'Content-type'  => 'application/json',
  'Accept'        => 'application/json',
  'Authorization' => 'Basic '.encode_base64(JIRA_USER().':'.JIRA_PASS()),
};

my $CHANGE_ROOT = shift;
my $CHANGE_LIST = shift;

# Skip changes to streams other than P4_STREAM
my @change_root = split '/', $CHANGE_ROOT;
my @stream = split '/', P4_STREAM();
for my $i (0 .. $#stream) {
  exit(0) if $change_root[$i] ne $stream[$i];
}

my $P4 = P4->new();
$P4->SetPort(P4_SERVER().':'.P4_PORT());
$P4->SetUser(P4_USER());
if (!$P4->Connect()) {
  log_failure('Could not connect to P4.');
}

my $changes = p4_get_files($CHANGE_LIST);

$P4->Disconnect();
undef $P4;

my $USER = $changes->{'user'};
my $VSS_ARGS = ' -Y'.ucfirst($USER).','.$USER.' -I-';
my $COMMENTS = $changes->{'comments'};
my $TICKET = $changes->{'ticket'};

my @vss_files;
foreach my $file (@{$changes->{'files'}}) {
  push @vss_files, vss_check_in($file);
}

if (!@vss_files) {
  log_failure('No files checked in to VSS.');
}

my $JIRA = REST::Client->new({'host' => JIRA_HOST()});
jira_save_files_modified($TICKET, \@vss_files);

print "Changed files:\n";
foreach my $file (@vss_files) {
  print $file->{'name'}.' '.$file->{'version'}."\n";
}

sub log_failure {
  my $message = shift;

  if (open FILE, '>>', 'c:/perforce/triggers/vss_copy_failures.log') {
    my @messages = ('',
      '*** '.localtime().' ***',
      'User: '.$USER,
      'Changelist: '.$CHANGE_LIST,
      $message,''
    );
    print FILE join("\n", @messages);
    close FILE;
  }
  print "Error copying changelist $CHANGE_LIST into VSS!\nPlease copy files manually.";
  if ($P4) {
    $P4->Disconnect();
  }
  exit(1);
}

sub p4_get_files {
  my $change_list = shift;

  my $change = $P4->RunDescribe($change_list)->[0];

  my $user = lc($change->{'user'});
  my $comments = $change->{'desc'};
  $comments =~ s/\n/ /g;
  my $ticket;
  my $project = JIRA_PROJECT();
  if ($comments =~ /^($project-\d+)/i) {
    $ticket = uc($1);
  }

  my @files;
  my $i=0;
  foreach my $file (@{$change->{'depotFile'}}) {
    if (my $file_data = file_data($file, $change->{'rev'}->[$i++])) {
      push @files, $file_data;
    }
  }
  return {
    'ticket'   => $ticket,
    'user'     => $user,
    'comments' => $comments,
    'files'    => \@files,
  };
}

sub p4_download_file {
  my $file = shift;
  my $version = shift;

  my $result = $P4->RunPrint($file.'#'.$version);
  my $data;
  foreach my $line (@{$result}) {
    $data .= $line if !ref $line;
  }

  if ($P4->ErrorCount()) {
    log_failure($P4->Errors());
  }
  return $data;
}

sub file_data {
  my $p4_file = shift;
  my $p4_version = shift;

  my @path = split /\//, $p4_file;
  my $file = pop @path;

  my @p4_stream = split /\//, P4_STREAM();
  foreach my $path (@p4_stream) {
    return if $path ne $path[0];
    shift @path;
  }

  my $project;
  my $folder = shift @path;
  if ($folder eq 'root') {
    $project = VSS_CORE();
  }
  elsif ($folder eq 'link') {
    $project = VSS_PIE();
    shift @path;
  }
  else {
    return;
  }

  return {
    'data'    => p4_download_file($p4_file,$p4_version),
    'name'    => $file,
    'path'    => \@path,
    'project' => $project,
  };
}

sub vss_check_in {
  my $file = shift;

  my $name = $file->{'name'};
  my $path = $file->{'path'};
  my $project = $file->{'project'};
  my $vss_file = join '/', $project,@{$path};

  vss_run('Workfold', '"'.$vss_file.'" "'.cwd().'"');

  $vss_file .= '/'.$name;
  vss_run('Checkout', '"'.$vss_file.'"');

  if (!open(FILE, '>', $name)) {
    log_failure('Could not write file ('.$vss_file.') '.$!);
    return;
  }
  print FILE $file->{'data'};
  close FILE;

  vss_run('Checkin', '"'.$vss_file.'" -C"'.$COMMENTS.'"');
  my $properties = vss_run('Properties', '"'.$vss_file.'"');
  my $version;
  foreach my $line (split /\n/, $properties) {
    if ($line =~ /^\s*Version:\s*(\d+)\s/) {
      $version = $1;
      last;
    }
  }
  unlink $name;

  return {
    'name'    => $name,
    'path'    => $path,
    'project' => $project,
    'version' => $version,
  };
}

sub vss_run {
  my $command = shift;
  my $args = shift;

  my $vss_command = VSS_PATH().' '.$command.' '.$args;
  $vss_command .= $VSS_ARGS if $USER ne P4_USER();
  $vss_command .= ' 2>&1 |';

  if (!open(VSS_COMMAND, $vss_command)) {
    log_failure('ss.exe can not be found: '.$!);
    return;
  }
  my $result;
  while (my $line = <VSS_COMMAND>) {
    $result .= $line if $line =~ /\S/;
  }
  close VSS_COMMAND;
  return $result;
}

sub jira_field_id {
  my $field_name = shift;

  my $field_id;
  my $jira_fields = jira_get('/field');
  foreach my $field (@{$jira_fields}) {
    if ($field->{'name'} eq $field_name) {
      $field_id = $field->{'id'};
      last;
    }
  }
  return $field_id;
}

sub jira_save_files_modified {
  my $ticket = shift;
  my $files_modified = shift;

  my $field_id = jira_field_id('Files Modified');
  my $ticket_data = jira_get_ticket($ticket, $field_id);

  $ticket_data->{'fields'}->{$field_id} = jira_update_files_modified($ticket_data->{'fields'}->{$field_id}, $files_modified);
  jira_put('/issue/'.$ticket, $ticket_data);
  return;
}

sub jira_get_ticket {
  my $ticket = shift;
  my @field_ids = @_;

  my $fields;
  if (@field_ids) {
    $fields = '?fields='.join(',', @field_ids);
  }
  return jira_get('/issue/'.$ticket.$fields);
}

sub jira_update_files_modified {
  my $current = shift;
  my $add_files = shift;

  my $files = {};
  foreach my $file (split /\n/, $current) {
    $file =~ s/\s+-\s+/-/g;
    $file =~ tr/\(\)//d;
    my @name;
    my @versions;
    foreach my $word (split /[\s,]+/, $file) {
      if ($word =~ /^v?(\d+)(-v?(\d+))?$/i) {
        my @range = $3 ? ($1 .. $3) : ($1);
        push @versions, @range;
      }
      else {
        push @name, $word;
      }
    }
    $files->{join(' ',@name)} = \@versions;
  }

  foreach my $file (@vss_files) {
    my @file_versions;
    my $name = join '/', @{$file->{'path'}},$file->{'name'};
    foreach my $project ('',$file->{'project'}) {
      my $full_path = $project ? $project.'/'.$name : $name;
      if (exists $files->{$full_path}) {
        my $versions = delete $files->{$full_path};
        push @file_versions, @{$versions};
      }
    }

    if (!grep {$_ == $file->{'version'}} @file_versions) {
      push @file_versions, $file->{'version'};
    }
    @file_versions = sort @file_versions;
    $files->{$name} = \@file_versions;
  }

  my @list;
  foreach my $file (sort keys %{$files}) {
    push @list, $file.' '.join(',', @{$files->{$file}});
  }
  return join "\n", @list;
}

sub jira_get {
  my $request = shift;

  $JIRA->GET($request, JIRA_HEADER());
  if ($JIRA->responseCode() ne '200') {
    log_failure($JIRA->responseContent());
  }
  return from_json($JIRA->responseContent());
}

sub jira_put {
  my $request = shift;
  my $data = shift;
  
  $JIRA->PUT($request, to_json($data), JIRA_HEADER());
  if ($JIRA->responseCode() ne '204') {
    log_failure('JIRA update failed '.$JIRA->responseCode().': '.$JIRA->responseContent());
  }
  return;
}
