# Automatically remove old patients from the Tracking Board

use IBEX::DB;
use IBEX::Permission;
use IBEX::Time;
use WWW::Mechanize;

my $DB = IBEX::DB->create();

# Minimum number of patients to keep in each department
my %min_patients = (
  'ED'  => 100,
  'ICU' => 50,
);

# Set to true to actually remove patients
my $do_remove = 1;

# Set to true to give all patients an urgency (even if they are not being removed)
my $set_urgencies = 0;

# Patients triaged within this percentage of time elapsed between the oldest
# triage date for a particular department and the current time will not be
# removed. For example, if the oldest triage time was 100 days ago, and this
# value is '10', patients triaged within the past 10 days will not be removed.
my $triage_spread_percent = 10;

# Patients with chart entries written within this number of days for something
# other than an ADMIN/chart write/chart print cannot be removed
my $chart_write_limit = 10;

my $site = 1;

my $server = 'localhost';
my $username = 'picis';
my $password = 'suspect1';

my $url_prefix = "http://$server";
my $mech = WWW::Mechanize->new(autocheck => 1);

my $current_timestamp = IBEX::Time::timestamp();
my $ts = substr($current_timestamp, 0, 12);
my $ds = substr($current_timestamp, 0, 8);
my $pw = crypt $password, $password;
my $grid = IBEX::Permission::WRITE_PERM() x IBEX::Permission::PERM_GRID_SIZE();

$DB->execute("UPDATE drs SET password='$pw',grid='$grid',datestamp='$ds',datesec='$ts',status='A' WHERE loginid=? AND site=?", $username, $site);

for my $site (1 .. 150) {
  if ($do_remove) {
    $mech->get("$url_prefix/ibex23.mpex?n=$site");
    $mech->field('i',$username);
    $mech->field('gilmore',$password);
    $mech->field('n', $site);
    $mech->submit();
    unless($mech->success()) {
      print "Could not log in to site $site.  Cannot continue\n";
      exit;
    }
  }

  my $org = $DB->select_row("SELECT * FROM org WHERE site=$site");
  my $opts = $org->{'opts'};
  my $data_items = $org->{'data_items'};

  # Turn off CareBridge
  substr($opts, 2, 1, 'N');

  # Make disposition only present on Dispo
  substr($data_items, 24, 1, 'P');

  my %diffs;
  foreach(keys(%min_patients)) {
    my $diff = IBEX::Time::diff_minutes($DB->select_row("SELECT top 1 ibex FROM pat WHERE site=$site AND dept='$_' ORDER BY ibex")->{'ibex'}, $current_timestamp) * ($triage_spread_percent / 100);
    print "Difference for $_: $diff\n";
    $diffs{$_} = $diff;
  }

  my (%total_pats, @update_eun);
  while (my $pat = $DB->select_rows("SELECT * FROM pat WHERE SITE=$site ORDER by ibex")) {
    $total_pats{$pat->{'dept'}}++;
    if (IBEX::Time::diff_minutes($pat->{'ibex'}, $current_timestamp) >= $diffs{$pat->{'dept'}}) {
      my $cmt = $pat->{'cmt1'} . $pat->{'cmt2'} . $pat->{'cmt3'};
      unless ($cmt =~ /DO NOT/i) {
        print "Could possibly remove $pat->{'lname'}, $pat->{'fname'} ($pat->{'ibex'}) from ", join(' ', grep { /\S/ } @{$pat}{'dept','ward','bed'}), ".\n";
        push(@possible_remove, $pat);
      }
    }
    push(@update_eun, $pat) if ($pat->{'eun'} !~ /\S/);
  }

  print "\n";

  my %fillvals;
  foreach(keys(%{$possible_remove[-1]})) {
    if ($_ eq 'exittype' || $_ eq 'exitcode') {
      my $res = $DB->select_row("SELECT TOP 1 exittype,exitcode FROM pat WHERE site=$site AND exittype=>' ' AND exitcode > ' '");
      $fillvals{'exittype'} = $res->{'exittype'};
      $fillvals{'exitcode'} = $res->{'exitcode'};
    } else {
      $fillvals{$_} = $DB->select_row("SELECT TOP 1 $_ FROM pat WHERE site=$site AND $_ > ' ' AND $_ != 0")->{$_};
    }
  }
  foreach('cmt1', 'cmt2', 'cmt3') {
    $fillvals{$_} =~ s/DO NOT//i;
  }

  # Do not remove a patient if their chart has been written to in the past
  # $chart_write_limit days for something other than a chart view/chart print.
  require 'lib34.ibx';
  my @fields;
  my $limit = IBEX::Time::subtract_days($chart_write_limit, $current_timestamp) . '59';
  if (@possible_remove) {
    $DB->execute("UPDATE org set opts='$opts', data_items='$data_items' WHERE site=$site");
  }
  foreach my $remove (@possible_remove) {

    # Skip when we can't remove any more patients
    next if ($total_pats{$remove->{'dept'}} <= $min_patients{$remove->{'dept'}});

    my $chart_file = IBEX::CHART::get_chart_file($site, $remove->{'ibex'});
    my @lines = reverse(@{IBEX::CHART::read_active_chart_lines($chart_file)});
    unless (@lines) {
      print "Not removing $remove->{'lname'}, $remove->{'fname'} ($remove->{'ibex'}) because they do not have a valid chart";
      next;
    }

    my $can_remove = 1;
    foreach my $line (@lines) {
      last if ($line->{'sys_time'} < $limit);
      if ($line->{'section'} ne 'ADMIN' && $line->{'section'} =~ /\S/ &&
          $line->{'part'} !~ /^CHART/ && $line->{'part'} =~ /\S/) {
        $can_remove = 0;
        print "Cannot remove patient $remove->{'lname'}, $remove->{'fname'} ($remove->{'ibex'}) from ", join(' ', grep { /\S/ } @{$remove}{'dept','ward','bed'}), " because of recent chart writes.\n";
        last;
      }
    }

    if ($can_remove) {
      print "Removing $remove->{'ibex'} ($remove->{'lname'}, $remove->{'fname'}) from ", join(' ', grep { /\S/ } @{$remove}{'dept','ward','bed'}), "\n";

      if ($do_remove) {
        foreach (keys(%fillvals)) {
          next if ($_ eq 'ord45');
          if ($remove->{$_} !~ /\S/) {
            $DB->execute("UPDATE pat SET $_='$fillvals{$_}' WHERE ibex='$remove->{ibex}' AND site=$site");
            my $err = $DB->error();
            if ($err) {
              print "Error updating values: '$err'\n";
            }
          }
          if ($_ eq 'exittype') {
            my $exitcode = $DB->select_row("SELECT dispo FROM dispo_type_mapping WHERE dispo_type=? AND site=?", $remove->{$_}, $site)->{'dispo'};
            $DB->execute("UPDATE pat SET $_='$exitcode' WHERE ibex='$remove->{ibex}' AND site=$site");
          }
        }

        my $resulting_patient = $DB->select_row("SELECT height,weight,bmi FROM pat WHERE ibex='$remove->{'ibex'}' AND site=$site");
        if ($resulting_patient->{'bmi'} > 0 && (!$resulting_patient->{'height'} || !$resulting_patient->{'weight'})) {
          $DB->execute("UPDATE pat SET bmi=NULL WHERE ibex='$remove->{ibex}' AND site=$site");
        }

        # Enter a diagnosis
        make_new_service($site, $remove->{'ibex'}, 'Q', 201);

        # Enter ED/MD levels if they are not present
        make_new_service($site, $remove->{'ibex'}, 'Q', 210);
        make_new_service($site, $remove->{'ibex'}, 'Q', 220);

        $mech->get("$url_prefix/ibex11.ibx?p=$remove->{'ibex'}&c=Y");

        $mech->field("inptype", ['dexit']);
        $mech->field("notestxt", ['This patient has been automatically removed by Automated Teresa Whelpley due to inactivity.']);

        $mech->submit();
      }

      my $pat_still_here = $DB->select_row("SELECT ibex FROM pat WHERE ibex='" . $remove->{'ibex'} . "'")->{'ibex'};
      if ($pat_still_here =~ /\S/) {
        print "  PATIENT WAS NOT REMOVED!\n";
        foreach(keys(%{$remove})) {
          $DB->execute("UPDATE pat SET $_=? WHERE ibex='$remove->{ibex}' AND site=$site", $remove->{$_});
        }
        my $content = $mech->content();
        if ($content =~ /<div class="edit_check_message">(.*?)<\/div>/) {
          my $msg = $1;
          $msg =~ s/<\/?.+>//gi;
          print "  Edit check message: $msg\n";
        }
      } else {
        $total_pats{$remove->{'dept'}}--;
      }
    }
  }

  if ($set_urgencies) {
    my @urgencies;
    while (my $res = $DB->select_rows("SELECT id,misc,name FROM idx WHERE type='Z' AND status in('A','D') AND misc>'' AND misc>' ' AND misc<>'A' AND site=$org->{'urgcs'}")) {
      push(@urgencies, $res);
    }

    if (@urgencies) {
      my $user = $DB->select_row('SELECT * FROM drs WHERE site=? AND loginid=?', $site, $username);

      foreach my $update_eun (@update_eun) {
        my $urgency = $urgencies[int(rand(@urgencies))];

        $DB->execute("UPDATE pat SET eun=?,ord42=? WHERE site=? AND ibex=?", $urgency->{'id'}, $urgency->{'misc'}, $update_eun->{'site'}, $update_eun->{'ibex'});

        my $chart_file = IBEX::CHART::get_chart_file($update_eun->{'site'}, $update_eun->{'ibex'});
        open my $TX, '>>', $chart_file;
        flock($TX, LOCK_EX);
        print $TX $current_timestamp, ':', $user->{'num'}, '|9|ADMIN|PATIENT DATA CHANGE|^s=Urgency: ', $urgency->{'name'}, "\n";
        close $TX;
      }
    }
  }

  $DB->execute("UPDATE org set opts='$org->{opts}', data_items='$org->{data_items}' WHERE site=$site");
}

sub make_new_service {
  my ($site, $ibex, $type, $service) = @_;

  my $table_row = $DB->select_row("SELECT * FROM trx WHERE type='$type' and service=$service AND site=$site AND name>' ' AND ibex='$ibex' AND status<>'I' ORDER BY ibex DESC");
  unless ($table_row->{'name'} =~ /\S/) {
    $table_row = $DB->select_row("SELECT * FROM trx WHERE type='$type' and service=$service AND site=$site AND name>' ' AND status<>'I' ORDER BY ibex DESC");
    trx_for_this_patient($table_row, $ibex);
  }
}

sub trx_for_this_patient {
  my ($table_row, $ibex) = @_;

  $table_row->{'ibex'} = $ibex;
  $table_row->{'trxdate'} = IBEX::Time::timestamp_no_seconds();
  $table_row->{'losecs'} = int(IBEX::Time::diff_seconds($ibex) + int(rand(3000)));
  $table_row->{'sysdate'} = IBEX::Time::timestamp();
  $table_row->{'name'} = substr($table_row->{'name'}, 0, 80);

  my $sql = "INSERT into TRX (" . join(',',keys(%{$table_row})) . ") VALUES (" . join(',', map { "'$_'"} values(%{$table_row})) . ")";
  $DB->execute($sql);
  my $err = $DB->error();
  if ($err) {
    print "Could not create trx entry: $err\n";
    print "SQL: $sql\n";
  }
}