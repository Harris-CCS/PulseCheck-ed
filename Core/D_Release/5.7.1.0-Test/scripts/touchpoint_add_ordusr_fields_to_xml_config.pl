## This script will update 'stats' (inbound order status) mappings for ordering user
##
use strict;
use DBI;
use File::Copy;
use File::Path;
use XML::Simple;

use constant {
  INTERFACE      => 'stats',
};

## New map rules ADT entry
my $map_rules = {
      '@results.entry user ID' => 
      '<rule type="map">
        <from component="1" field="16" segment="OBR" subcomponent="" />
        <to field="@results.entry user ID" />
      </rule>',
      '@results.entry user lname' => 
      '<rule type="map">
        <from component="2" field="16" segment="OBR" subcomponent="" />
        <to field="@results.entry user lname" />
      </rule>',
      '@results.entry user fname' => 
      '<rule type="map">
        <from component="3" field="16" segment="OBR" subcomponent="" />
        <to field="@results.entry user fname" />
      </rule>'
};

# get ibex share root
my $ibex_root = _get_ibex_root();

## current config and backup directory
my $config_path = $ibex_root."link\\\\pie\\\\config";
my $backup_path = $ibex_root."link\\\\pie\\\\config\\\\backupxml";

open(LOG,">>$config_path\\add_custom_indicator_map_rules_xml_error.log");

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
   
        # check to see if rules were already added and if not add them otherwise skip entries 
        if(my $rules = $rulepath->{'rule'}) {
          print LOG "\tfound $path_name rules\n";
          my $found_map = 0;
          my $skip_list = {};

          # Do map rule 
          for my $rule (@$rules) {
            next if $rule->{'type'} ne 'map';
            my $to = $rule->{'to'};
            if ( $to->[0] && $to->[0]->{'field'} =~ /custom_indicators/ig ) {
              if ( exists $map_rules->{ $to->[0]->{'field'} } ) {
                 $skip_list->{ $to->[0]->{'field'} } = 1;
              }
            }
          }

          # add new map rules to config
          for my $entry ( keys % { $map_rules } ) {
            next if ( exists $skip_list->{ $entry } );
            print LOG "\tAdding new rule",$entry,"\n";
            push @$rules, $map_rule->{ $entry }->{'rule'}->[0];
            $map_update++;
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

