use strict;

# Maintenance constants for operational settinge
#
# A = Finance, B = Dept & Patient, C = Dept & Finance, P = Patient
#
my $VALID_PATIENT_RULESETTING = 'ABCP';

package IBEX::PATIENT_INTERVAL::HANDLER;

  use Data::Dumper;
  use Win32::File qw/GetAttributes SetAttributes/;
  use IBEX::EMR;

  require 'InsightED/utils.pm';

  sub new {
    my ( $class, $cfg ) = @_;
    my $self = bless { },$class;

    # For Patient Rules, the, files with names based on the 'ibex' number are stored in a directory
    # located in the same directory where all interface log files are stored.
    $cfg->{'queue_dir'} = 'rul' if ! $cfg->{'queue_dir'};
    $self->{'queue_dir'} = $cfg->{'settings'}->{'log_root'}.'/rul/';
    mkdir $self->{'queue_dir'};

    $self->{'root'}  = &IBEX::UTILS::get_root;
    $self->{'log'}   = $cfg->{'log'};
    $self->{'queue'} = $cfg->{'process_queue'};
    $self->{'force'} = $cfg->{'force'} || 3600; # use the defined value or a value of 60 minutes.
    # Set up the items to display in the main rules engine hourly statistics
    push @{$cfg->{'stats_log'}}, 'Patient queue statistics';
    $self->{'stats'} = $cfg->{'stats'};

    # Re-load the file sizes of the chart files and lab result files for tracking board patients...
    # This minimizes the restart time by not running rues on patients whos data hasen't changed.
    $self->{'patients_log'} = $cfg->{'settings'}->{'root'}.'/patient_rules.dat';
    open DAT, $self->{'patients_log'};
    my $code = join '', <DAT>;
    close DAT;
    my $VAR1;
    eval ( $code );
    for ( keys %{$VAR1} ) {
      $self->{$_} = $VAR1->{$_};
    }
    $self;
  }

  # This data can be kept for the entire run.

  sub notify {
    my $self = shift;

    use constant LOAD_CHART => 1;
    use constant LOAD_LAB   => 2;
    use constant LOAD_BOTH  => 3;
    use constant FORCE      => 4;


    # find the valid sites on each interval to allow for site settings to change.
    my @valid_sites;
    my $org = &IBEX::UTILS::sql_list ( "SELECT opts,site FROM org WHERE status='A'" );
    foreach ( @{$org} ) {
      my $site_setting = substr ( $_->{'opts'}, 214, 1 );
      push ( @valid_sites, $_->{'site'} ) if $site_setting =~ /[$VALID_PATIENT_RULESETTING]/;
    }
    $self->{'valid_sites'} = join(',', @valid_sites);
    return unless $self->{'valid_sites'};

    my $ROOT = $self->{'root'};

    # reason for patient being queued (this iteration)
    my $file_queue    = 0;  # ibex number file in \ibex\link\rul
    my $chart_queue   = 0;  # patient chart file size increase
    my $orders_queue  = 0;  # patient orders file size increase
    my $force_queue   = 0;  # patient has not been processed before the force timer expired
    my $removed_queue = 0;  # patient has been removed from the ED

    # Process the patients on the tracking board.
    my ( %board, %ibex_queue, %ibex_site );
    my $pat = &IBEX::UTILS::sql_list ( "SELECT ibex,site,acctnum FROM pat WHERE site IN ($self->{'valid_sites'})" );
    foreach ( @{$pat} ) {
      my $ibex = $_->{'ibex'};
      $ibex_site{$ibex} = $_->{'site'};
      $board{$ibex} = 1;
      # Check for changes in the size of the Chart file
      my $emr = IBEX::EMR->new($_->{'site'},$ibex);
      my $size = $emr ? $emr->get_highest_line_number() : 0;
      if ( $size != $self->{'patient_chart'}{$ibex} ) {
        $self->{'patient_chart'}{$ibex} = $size;
        $self->{'force_time'}{$ibex} = time();
        $ibex_queue{$ibex} = LOAD_CHART;
        $chart_queue++;
      }
      # Check for changed in the size of the Orders file
      my $orders_file = $ROOT . 'link' . $IBEX::DIR . 'ord' . $IBEX::DIR . $_->{'site'} . '-' . $_->{'acctnum'} . '.txt';
      unless ( -e $orders_file ) {
        $orders_file = $ROOT . 'link' . $IBEX::DIR . 'ord' . $IBEX::DIR . $_->{'site'} . $_->{'acctnum'} . '.txt';
      }

      if ( $_->{'acctnum'} && -e $orders_file ) {
        $size = ( -s $orders_file ) || 0;
        if ( $size != $self->{'patient_order'}{$ibex} ) {
          $self->{'patient_order'}{$ibex} = $size;
          $self->{'force_time'}{$ibex} = time();
          $ibex_queue{$ibex} = $ibex_queue{$ibex} == LOAD_CHART ? LOAD_BOTH : LOAD_LAB;
          $orders_queue++;
        }
      }
      next if $ibex_queue{$ibex};
      # 'force' the execution of a patient who has not been checked for the defined time
      $self->{'force_time'}{$ibex} = time() if ! exists $self->{'force_time'}{$ibex};
      if ( time() > ( $self->{'force_time'}{$ibex} + $self->{'force'} ) ) {
        $self->{'force_time'}{$ibex} = time();
        $ibex_queue{$ibex} = FORCE;
        $force_queue++;
      }
    }
  
    # Run entries that were queued by file if not on the tracking board
    IBEX::UTILS::check_timezone_change($self->{'log'});
    opendir Q, $self->{'queue_dir'};
    foreach ( grep/\d/, readdir(Q) ) {
      unlink ( $self->{'queue_dir'} . $_ );
      $_ =~ /^(\d+)/;
      next if $board{$1} && $ibex_queue{$1};
      $self->{'patient_chart'}{$1} = -1; # run the rules without incrementing the $removed_queue
      $ibex_queue{$1} = LOAD_BOTH;
      my $hst = &IBEX::UTILS::sql_hash ( "SELECT site,acctnum FROM hst WHERE ibex = '$1'" );
      $ibex_site{$1} = $hst->{'site'};
      $file_queue++;
    }
    closedir Q;

    # Run the cached entries of info for patients no longer on the tracking board one more time
    foreach ( keys %{$self->{'patient_chart'}} ) {
      next if exists $board{$_};
      $removed_queue++ if $self->{'patient_chart'}{$_} > 0; # Chart info is from when on the tracking board
      $ibex_queue{$_} = LOAD_BOTH;
    }

    # queue the chart for processing.
    my $queue_entry = 0;
    my $queue_count = scalar ( keys %ibex_queue );
    foreach my $ibex ( keys %ibex_queue ) {
      $queue_entry++;
      my $xml = '<ibexrulequeue ibex="'.$ibex.'" site="'.$ibex_site{$ibex}.'" entry="'.$queue_entry.'"';
      $xml .= ' load_chart="1"' if $ibex_queue{$ibex} == LOAD_BOTH or $ibex_queue{$ibex} == LOAD_CHART;
      $xml .= ' load_lab="1"'   if $ibex_queue{$ibex} == LOAD_BOTH or $ibex_queue{$ibex} == LOAD_LAB;
      $xml .= ' delete="' . join( '|', @{$self->{'delete_ibex'}} ) . '"' if $queue_entry == 1 && exists $self->{'delete_ibex'};
      $xml .= ' last="1"' if $queue_entry == $queue_count;
      $xml .= ' />';
      push @{$self->{'queue'}}, $xml;
      $self->{'log'}->debug( 'Queueing entry '.$xml );
      delete $self->{'delete_ibex'};
    }
    
    foreach my $ibex ( keys %{$self->{'patient_chart'}} ) {
      unless ( $board{$ibex} ) {
        # Add the ibex to list to be deleted on the next iteration if not on the tracking board
        push @{$self->{'delete_ibex'}}, $ibex;
        # remove the local filesize info
        delete $self->{'patient_chart'}{$ibex};
        delete $self->{'patient_order'}{$ibex};
      }
    }
    
    # Store the file sizes of the charts and lab files for patients on the tracking board to reduce re-start time 
    my %patients_log = (
      'patient_chart'   => $self->{'patient_chart'},
      'patient_order'   => $self->{'patient_order'},
    );
    SetAttributes($self->{'patients_log'},0);
    open DAT, '>' . $self->{'patients_log'};
    print DAT Dumper ( \%patients_log );
    close(DAT);
    
    # generate debug output and the output for the hourly log
    $self->{'log'}->debug("Interval handler - queued by: file($file_queue), chart($chart_queue), order($orders_queue), force($force_queue), remove($removed_queue)");
    $self->{'file_queue'}    += $file_queue;
    $self->{'chart_queue'}   += $chart_queue;
    $self->{'orders_queue'}  += $orders_queue;
    $self->{'force_queue'}   += $force_queue;
    $self->{'removed_queue'} += $removed_queue;
    $self->{'stats'}->{'Patient queue statistics'} = sprintf(
      'Interval handler - queued by: file(%d), chart(%d), order(%d), force(%d), remove(%d)',
        $self->{'file_queue'}, $self->{'chart_queue'}, $self->{'orders_queue'}, $self->{'force_queue'}, $self->{'removed_queue'}
    );
  }

  sub DESTROY {
    $_[0]->{'queue'} = undef;
  }

1;
