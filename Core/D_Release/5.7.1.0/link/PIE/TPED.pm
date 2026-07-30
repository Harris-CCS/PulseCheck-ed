######################################error_######################################
## PACKAGE TPED
## TouchPoint Environment Configuration Package
############################################################################
package TPED;

use Win32;
use DBI;
use TPED::Exception;
use Exporter 'import';
use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
our @EXPORT = qw( IBEXROOT LOCALROOT TPEDROOT SERVICE INSTANCE );

our $AUTOLOAD;

## Check for ARGV[0] must be a numeric value
##
my $instance = ( $ARGV[0] =~ /^\d+/ ? $ARGV[0] : 1 );

my ($root, $ibexroot, $pieroot, $service);

my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
for my $key (keys %$regkey) {
    if ($key =~ /ibex pie $instance/i) {
	$service  = $regkey->{$key}->{'DisplayName'};
        ($root)   = $regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?(\/|\\)link/i;
        $ibexroot = Win32::GetFullPathName($root."\\root");
        $pieroot  = Win32::GetFullPathName($root."\\link\\pie");
        last;
    }
}

if ( not defined( $root ) ) {
    print STDERR __PACKAGE__.": can't find TPED $instance installation\n";
} else {
    ## directories to add to @INC
    ##
    my @roots = (
                  $pieroot,
                  $ibexroot,
                  $pieroot . "\\lib",
                  $pieroot . "\\output",
                  $pieroot . "\\modules",
                  $pieroot . "\\validate",
                  $pieroot . "\\transform",
                  $pieroot . "\\modules\\outbound",
                );

    foreach my $path ( @roots ) {
        my $secceeded;
        eval {
            $secceeded = add_inc ($path);
        };
        print STDERR __PACKAGE__.": ".$@."\n" if $@;
        print STDERR __PACKAGE__.": duplicated path '$path'\n" if not $secceeded;
    }
}

## Get shared ibex root from ORG
##
my $share_root = _get_shared_ibex_root();

## Constant sub routines
##
sub SERVICE    { $service };
sub SHARE_ROOT { $share_root };
sub IBEXROOT   { $ibexroot };
sub TPEDROOT   { $pieroot };
sub CONFIGROOT { "$pieroot\\config" };
sub INSTANCE   { $instance };
sub LOCALROOT  { $root . "\\" };

## Returns shared ibex root from org
##
sub _get_shared_ibex_root {
  my $dbh = DBI->connect("dbi:ODBC:ibex", undef, undef, { PrintError => 0 , AutoCommit => 1})
                        or die "Cannot get database handle: $DBI::errstr, $!\n";

  my $sth = $dbh->prepare("SELECT root FROM org WHERE site =1")
            or die "Cannot prepare select: $DBI::errstr, $!\n";

  $sth->execute() or die "Cannot execute prepare: $DBI::errstr, $!\n";

  my $root;

  while ( my $res = $sth->fetchrow_hashref()) {
    $res->{'root'} =~ s/\s*$//;
    $root = $res->{'root'};
  }

  $sth->finish;

  return $root;
}

sub add_inc {
    my ($path) = @_;
    -d $path || die "path $path does not exist";
    foreach my $inc (@INC) {
        return 0 if ($inc eq $path);
    }
    unshift @INC, $path;
    return 1;
}

## AUTOLOAD - gets or sets object property key/values, also returns timestamp
##
## parameters - 2
##   1. object ( TPED::* )
##   2. property name => value ( optional )
##
## returns
##   1. property object value
##   2. formatted localtime entry
##   3. Throws TPED::Exception
##
sub AUTOLOAD {
  my ( $self, %args ) = @_;

  if ( $AUTOLOAD =~ /TPED\:+.*\:+set/i ) {
      for my $property ( keys %args ) {
        $self->{ $property } = $args{ $property };
      }
  } elsif ( my ( $property ) = $AUTOLOAD =~ /TPED\:+.*\:+get_(.*)/i ) {
     if ( ref $self->{ $property } eq ref {} ) {
       if ( exists $self->{ $property }->{ $args{ 'section' } } ) {
         return $self->{ $property }->{ $args{ 'section' } };
       }
     }
     return ( $self->{ $property } =~ /\S/ ? $self->{ $property } : undef );
  } elsif ( $AUTOLOAD =~ /TPED\:+.*:+error_time/i ) {
      my $now = localtime();
      return $now;
  } elsif ( $AUTOLOAD =~ /TPED\:+.*:+DESTROY/i ) {
      undef;
  } else {
     ## Check to see if oject has property from parameter
     ##
     my ( $property ) = $AUTOLOAD =~ /TPED\:+.*\:+(.*)/i;
     if ( ref $self->{ $property } eq ref {} ) {
       if ( exists $args{ 'reference' } && exists $self->{ 'reference' } ) {
           return $self->{ 'reference' }->{ $args{ 'reference' } };
       }
       if ( exists $args{ 'interface' } && $args{ 'interface' } =~ /\S/ ) {
         if ( exists $args{ 'section' } && $args{ 'section' } =~ /\S/ ) {
           return $self->{ $property }->{ $args{ 'interface' } }->{ $args{ 'section' } };
         }
         return $self->{ $property }->{ $args{ 'interface' } };
       }
       return $self->{ $property };
     }

     if ( exists $self->{ $property } && $self->{ $property } =~ /\S/ ) {
       return $self->{ $property };
     }

     ## No direct property defined throw exception
     ##
     die TPED::Exception->new( 'error_message' => __PACKAGE__.'::AUTOLOAD - [' . $AUTOLOAD . '] undefined' );  
    }
}

1;

__END__