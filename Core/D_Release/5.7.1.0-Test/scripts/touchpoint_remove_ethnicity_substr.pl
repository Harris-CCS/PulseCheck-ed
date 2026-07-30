## This script will remove ADT substring transform for ethnicity 
##
use strict;
use DBI;
use File::Copy;
use File::Path;
use XML::Simple;
use Data::Dumper;

use constant {
  INTERFACE      => 'adt',
};

# The following tranform will be removed
my $map_rules = {
      'patient.ethnicity' => 
      '<rule type="transform">
        <action type="substring">
          <length>4</length>
        </action>
        <description>Trim field to 4 character</description>
        <field name="patient.ethnicity" />
        <immutable type="true" />
        <required type="false" />
        <to></to>
      </rule>'
};


# get ibex share root
my $ibex_root = _get_ibex_root();

## current config and backup directory
my $config_path = $ibex_root."link\\\\pie\\\\config";
my $backup_path = $ibex_root."link\\\\pie\\\\config\\\\backupxml";

open(LOG,">>$config_path\\remove_ethnicity_transform_rule_xml_error.log");

my ($SS,$MN,$HH,$DD,$MM,$YY,,,) = localtime(time);
my $ext = sprintf("%02d%02d%4d".'-'."%02d%02d%02d", $MM+1, $DD, $YY+1900, $HH, $MN, $SS);

unless(-d $backup_path) {
  eval { mkpath($backup_path) };
  if ($@) {
    print LOG "Couldn't create $backup_path: $@\n";
    $backup_path = $ibex_root;
  }
}

my $xml_parser  = new XML::Simple(
  'KeyAttr'    => [],
  'KeepRoot'   => 1,
  'ForceArray' => 1
);

## Load new transform rules into hash and map rule via parser
##
my $map_rule = {};
for my $rule ( keys %{$map_rules} ) {
  $map_rule->{ $rule } = $xml_parser->XMLin( $map_rules->{ $rule } );
}

## Open directory to TPED config files n.xml
if(opendir(my $dh,"$config_path")) {
  ## iterate through each file
  for my $file (grep /^[0-9]+\.xml$/i, readdir($dh)) {
    my $filepath = "$config_path\\\\$file";
    my $config   = load_config($filepath);
    print LOG "Checking file $file\n";  
    my $map_update       = 0;
    my $transform_update = 0;
	  
    foreach my $path_name (keys %{$config->{'instance'}->[0]->{'paths'}->[0]}) {
      if ($path_name =~ /^${\(INTERFACE())}/) {
        my $rulepath = $config->{'instance'}->[0]->{'paths'}->[0]->{$path_name}->[0];
        print LOG "\tfound $path_name\n";
   
        if(my $rules = $rulepath->{'rule'}) {
          print LOG "\tfound $path_name rules\n";
          my $found_map = 0;

	  for(my $i; $i <= $#{ $rules }; $i++){
            my $rule = $rules->[$i]; 
	    next if $rule->{'type'} ne 'transform';
            if ( $rule->{'field'}->[0]->{'name'} =~ /patient.ethnicity/ig ) {
		 print LOG "Deleting Transform: $rule->{'field'}->[0]->{'name'}\n";
		 # splice out that rule which needs to be removed
		 splice @$rules, $i, 1;
		 $map_update++;
            }
          }
        }
      }
    }
    if ( $map_update ) {
      print LOG "saving changes\n";
      my $backupname = "$backup_path\\$file.$ext";
      if (-f $backupname) {
        my $counter = 1;
        do {
          $ext = sprintf '-%03d', $counter++;
        } while (-f $backupname.$ext);
        $backupname .= $ext;
      }
      if (! copy($filepath, $backupname)) {
        print LOG "failed to backup config file $file $!\n";
      }       
      
      my $xml = XMLout($config, 'KeepRoot' => 1, 'RootName' => '', 'OutputFile' => "$config_path\\$file");
    }
  }

  closedir $dh;
}

## loads the n.xml file and returns 
## a hash reference to the contents
##
sub load_config {
  my $config_path = shift;

  my $xml_parser  = new XML::Simple(
    'KeyAttr'    => [],
    'KeepRoot'   => 1,
    'ForceArray' => 1
  );

  my $local_config;

  eval {
    $local_config = $xml_parser->XMLin($config_path);
  };

  if ($@) {
    print LOG "Error config file $config_path $!\n";
    return undef;
  }
  return $local_config;
}

sub _get_ibex_root {
  my $dbh = DBI->connect("dbi:ODBC:ibex", undef, undef, { PrintError => 0 , AutoCommit => 1})
                        or die "Cannot get database handle: $DBI::errstr, $!\n";
                        
  my $sql = 'SELECT root FROM org WHERE site = 1';
  my $sth = $dbh->prepare("SELECT root FROM org WHERE site =1")
            or die "Cannot prepare select: $DBI::errstr, $!\n";
  $sth->execute() or die "Cannot execute prepare: $DBI::errstr, $!\n";
  my $ibex_root;
  while ( my $res = $sth->fetchrow_hashref()) {
    $res->{'root'} =~ s/\s+$//;
    $ibex_root = $res->{'root'};
  }
  $sth->finish;

  return $ibex_root;
}

