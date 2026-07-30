use strict;

package P4Wrapper::CommandLine;

use constant {
  DEFAULT_PATH => '//PulseCheck/' . $ENV{'P4_PROJECT'} . '/root/',

  PARAMS => {
    'port'   => 'p',
    'user'   => 'u',
    'client' => 'c',
  },

  USERS => {
    'arubin'       => 'Anthony Rubin',
    'bharum'       => 'Brad Harum',
    'bskeen'       => 'Brian Skeen',
    'cchoi'        => 'Cecil Choi',
    'dedwards'     => 'Darrin Edwards',
    'dvose'        => 'Deborah Vose',
    'dshternberg'  => 'Dmitriy Shternberg',
    'gkoester'     => 'Gary Koester',
    'gaugustine'   => 'Greg Augustine',
    'jhoos'        => 'Jim Hoos',
    'jhumanski'    => 'John Humanski',
    'jhe'          => 'Joseph He',
    'jtoth'        => 'Joseph Toth',
    'jwade'        => 'Joe Wade',
    'mamoore'      => 'Matthew Moore',
    'mluehti'      => 'Martin Luethi',
    'ndandrea'     => 'Nick D\'Andrea',
    'ptian'        => 'Peter Tian',
    'pmilindawad'  => 'Poramin Milindawad',
    'rrarey'       => 'Ray Rarey',
    'sphelan'      => 'Sean Phelan',
    'skoneru'      => 'Sarada Koneru',
    'xtan'         => 'Xiaojun Tan',
    'zsyed'        => 'Zshawn Syed',
  },
};

sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {
    'params' => {},
  }, $class;

  $self->params($params);
  $self->set_stream($params->{'stream'}) if $params->{'stream'} && $params->{'client'};
  return $self;
}


sub date_stamp {
  my $self = shift;
  my $date = shift;

  my @date = localtime($date);
  return sprintf '%4d%02d%02d%02d%02d%02d', $date[5]+1900, $date[4]+1,$date[3],$date[2],$date[1],$date[0];
}

# Method:  diff_file
#
# Purpose: Display a diff between the local file and the P4 file
#
# Params:  1: Path to file
#          2: Optional revision number. If not provided, latest is used
#
# Returns: Diff output
sub diff_file {
  my ($self, $file, $revision) = @_;

  my $cmd = 'diff -f -dnw';
  $cmd .= " %s[$revision]" if $revision;

  return ""; # This routine does not work yet

  return $self->run($cmd, $file);
}

sub edit_file {
  my ($self, $file) = @_;

  my $opened;
  if ($self->file_revision($file)) {
    $opened = $self->run('edit', $file);
  }
  else {
    $opened = $self->run('add', $file);
  }
  my $revision = 0;
  if ($opened =~ /^.+#(\d+) - opened for/) {
    $revision = $1;
  }
  return $revision;
}

# Method:  file_checked_out
#
# Purpose: Determine who currently has a file checked out
#
# Params:  1: Path to file
#
# Returns: User name for user with file checked out, or undef if the
#          file is not currently chekced out.
sub file_checked_out {
  my ($self, $file) = @_;

  my $result = $self->run('opened -a', $file);

  if ($result =~ / by (\w+)@/) {
    return $1;
  }
  return;
}

# Method:  file_info
#
# Purpose: Retrieve the information for a specific version of a file in P4.
#          If a version number is not provided, it will default to the most
#          recent version.
#          NOTE: This will skip over file roll backs
#
# Params:  1: Path to file
#          2: (Optional) version number
#
# Returns: Hash reference with the following information:
#           - action:  Action taken on the file
#           - comment: The user's comments
#           - date:    Date of checkin
#           - jira:    JIRA ticket number (or NTR) if comment contains either
#           - path:    P4 path to file
#           - time:    Time of checkin
#           - user:    User name
#           - version: Version number
sub file_info {
  my ($self, $file, $revision_num) = @_;

  my $result = $self->run('filelog -l -t', $file);

  my @blocks = split(/\.\.\. #/, $result);
  chomp(my $path = shift(@blocks));

  my $use_block = $blocks[0];
  if ($revision_num > 0) {
    $use_block = '';
    foreach my $b (@blocks) {
      if ($b =~ /^$revision_num /) {
        $use_block = $b;
        last;
      }
    }
  }
  $use_block =~ s/\s+$//s;

  my %info;
  if ($use_block =~ /(\d+) change (\d+) (\w+) on (\d+\/\d+\/\d+) (\d+:\d+:\d+) by (\w+)@\w+ \(\w+\)\s+(.+)/is) {
    @info{'version', 'changeset', 'action', 'date', 'time', 'user', 'comment'} = ($1, $2, $3, $4, $5, $6, $7);
    $info{'comment'} =~ s/(?:\n\s*)+/. /g; # Newlines/spaces converted to '. '.

    # Path was stored at the start
    $info{'path'} = $path;

    # Put in JIRA ticket number if we can find it in the comment
    if ($info{'comment'} =~ /PC\s*(?:[ _-])?\s*(\d+)/) {
      $info{'jira'} = 'PC-' . $1;
    } elsif ($info{'comment'} =~ /\bNTR\b/i) {
      $info{'jira'} = 'NTR';
    }

    # For rollbacks, determine the rollback revision and decrement it to find
    # the current file information
    if ($info{'comment'} =~ /^Back out revision (\d+)/) {
      my $revision = $1;
      $revision = $revision-1 if ($revision > 1);
      if ($revision) {
        return $self->file_info($file, $revision);
      }
    }
  }

  return \%info;
}

# Method:  file_revision
# Purpose: Retrieve the current file revision number
# Params:  0: File name/path.
# Returns: Revision number (0 if not found or something goes wrong)
sub file_revision {
  my ($self, $file) = @_;

  my $result = $self->run('files', $file);
  my $revision = 0;
  if ($result =~ /^.+#(\d+) - /) {
    $revision = $1;
  }
  return $revision;
}

sub get_client {
  my $self = shift;
  my $client = shift || $self->params('client');

  return $self->get_form('client', $client);
}

sub get_form {
  my ($self, $type, $param) = @_;

  my $form = $self->run($type . ' -o ' . $param);
  return $self->parse_form($form);
}

# Method:  last_comment
# Purpose: Retrieve the last comment for a P4 checkin
# Params:  0: File name/path.
# Returns: Comment applied to most recent version of a file in P4
sub last_comment {
  my ($self, $file) = @_;

  my $info = $self->file_info($file);

  return $info->{'comment'};
}

# Method:  last_modified
# Purpose: Determine the user responsible for the last modification made
#          to a file in P4.
# Params:  0: File name/path.
#          1: Flag to return results for automated tests.
# Returns: User name or (in the case of param 1) a string that says
#          " (Last Modified by: user name)", or a blank if something goes wrong.
sub last_modified {
  my ($self, $file, $for_tests) = @_;

  my $info = $self->file_info($file);

  my $user_name = lc($info->{'user'});
  if (exists USERS->{$user_name}) {
    return ($for_tests) ? " (Last Modified by: " . USERS->{$user_name} . ")" : USERS->{$user_name};
  }
}

sub make_date {
  my $self = shift;
  my $date = shift;

  my @date = localtime($date);
  return sprintf '%4d/%02d/%02d %02d:%02d:%02d', $date[5]+1900, $date[4]+1,$date[3],$date[2],$date[1],$date[0];
}

# Method:  p4_path
# Purpose: Given a filesystem path to a file, determine the corresponding P4 path
# Params:  0: File name/path.
# Returns: P4 path for file
sub p4_path {
  my ($self, $file) = @_;

  return $self->_clean_file_for_p4($file);
}

sub params {
  my $self = shift;
  my @params = @_;

  if (!@params) {
    return $self->{'params'};
  }
  my $params;
  if (@params == 1) {
    if (!ref $params[0] && exists PARAMS()->{$params[0]}) {
      return $self->{'params'}->{$params[0]};
    }
    if (ref $params[0] eq ref {}) {
      $params = $params[0];
    }
  }
  elsif (!(@params % 2)) {
    $params = {@params};
  }
  if ($params) {
    foreach my $param (keys %{PARAMS()}) {
      if (exists $params->{$param}) {
        $self->{'params'}->{PARAMS->{$param}} = $params->{$param};
      }
    }
  }
  return;
}

sub parse_form {
  my ($self, $info) = @_;

  my $data = {};
  my $last_field;
  foreach my $line (split /\n/, $info) {
    next if $line =~ /^#/;
    next if $line !~ /\S/;
    my $field;
    my $value;
    if ($line =~ /^\S/) {
      ($field, $value) = split /:/, $line, 2;
      $value =~ s/^\s+//;
      $last_field = $field if !$value;
    }
    else {
      $field = $last_field;
      $value = $line;
      $value =~ s/^\s+//;
      if ($data->{$field}) {
        $value = $data->{$field}."\n".$value;
      }
    }
    $data->{$field} = $value;
  }

  return $data;
}

sub print_form {
  my ($self, $form) = @_;

  my $file = 'form_'.$self->date_stamp().'.txt';
  open my $handle, '>', $file;
  foreach my $field (keys %{$form}) {
    print $handle ucfirst $field.':';
    my $value = $form->{$field};
    if (ref $value eq ref []) {
      print $handle "\n";
      foreach my $line (@{$value}) {
        print $handle "\t$line\n";
      }
    }
    else {
      print $handle "\t$value\n";
    }
  }
  close $handle;
  return $file;
}

# Method:  run
#
# Purpose: Run P4 commands and return results
#
# Params:  0: Command
#          1: File
#          2: Form
#
#          Note that by default if a file is provided it will be appended
#          to the end of the command. If for some reason you do not want
#          it to do this, you can specify the command with a '%s' formatter
#          and it will be replaced with the file.
#
# Returns: Results of command
sub run {
  my ($self, $p4_command, $file, $form) = @_;

  my $command = 'p4';
  foreach my $flag (keys %{$self->{'params'}}) {
    $command .= ' -' . $flag . ' "' . $self->{'params'}->{$flag} . '"';
  }
  $command .= ' ' . $p4_command;

  if ($file) {
    my $p4_file = $self->_clean_file_for_p4($file);
    if ($command =~ /%s/) {
      $command = sprintf($command, $p4_file);
    } else {
      $command .= ' "' . $p4_file . '"';
    }
  }

  my $form_file;
  if ($form) {
    $form_file = $self->print_form($form);
    $command .= ' -i < ' . $form_file;
  }
  $command .= ' 2>&1';

  my $result = `$command`;
  unlink $form_file if $form_file;
  return $result; #join '', @result;
}

sub save_label {
  my ($self, $label, $view) = @_;

  my @change = split /\s+/, $self->run('changes -m 1 ' . $view);

  my $form = $self->get_form('label',$label->{'label'});
  $form->{'owner'} = $label->{'user'};
  $form->{'description'} = $label->{'comment'};
  $form->{'update'} = $self->make_date($label->{'date'});
  $form->{'view'} = $view;
  $form->{'revision'} = '@'.$change[1] if @change;

  my $result = $self->run('label -f', undef, $form);
  return $result;
}

sub set_stream {
  my ($self, $stream) = @_;

  return if $self->run('opened');

  my $client = $self->params('client');
  my $result = $self->run('client -s -S ' . $stream . ' ' . $client);
  return $result eq 'Client '.$client.' set.';
}

sub submit_change {
  my ($self, $files, $change) = @_;

  my $opened;
  my $path = $change->{'depot'}.$change->{'stream'};
  foreach my $file (@{$files}) {
    $opened++ if $self->edit_file($path.$file->{'folder'}.$file->{'file'});
  }

  my $number = 0;
  if ($opened) {
    my $form = $self->get_form('change');
    $form->{'description'} = $change->{'comment'};
    my $result = $self->run('submit', undef, $form);
    my @result = split /\s+/, $result;
    if (@result) {
      $number = $result[1];
      $form = $self->get_form('change',$number);
      $form->{'user'} = $change->{'user'};
      $form->{'date'} = $self->make_date($change->{'date'});
      $result = $self->run('change -f', undef, $form);
      $number = 0 if $result !~ /updated/;
    }
  }
  return $number;
}

# Method:  _clean_file_for_p4
# Purpose: Take a full file path and clean it up for use in P4.
# Params:  0: File path
# Returns: Modified file path
sub _clean_file_for_p4 {
  my ($self, $file) = @_;

  $file =~ s/\\/\//g;
  $file =~ s/^.+root\/+//i;

  # File resides in $ROOT and appears to be user-facing Perl,
  # so let's try to clean it up more and associate it with an
  # actual file in VSS if it looks like someone is renaming
  # files and putting them into the filesystem
  if ($file !~ /[\/\\]/ && $file =~ /\.(?:mpex|ibx|pm|pl)/i) {
    # Remove anything after a valid extension
    $file =~ s/(\.mpex|ibx|pm|pl).*$/$1/i;

    # Remove anything that deviates from our usual naming convention
    if ($file =~ /((bb|hand|ibex|index|lib|med|rep|site|sitehand)[0-9a-z][0-9a-z])/i) {
      my $name = $1;
      $file =~ s/^.+\./$name./;
    }
  }

  $file = DEFAULT_PATH . $file unless $file =~ /^\/\/PulseCheck/i;

  return $file;
}

1;
