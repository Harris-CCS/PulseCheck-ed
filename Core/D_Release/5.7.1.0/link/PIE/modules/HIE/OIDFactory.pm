############################################################################
## CLASS HIE::OIDFactory
############################################################################
package HIE::OIDFactory;

use strict;
use Win32::TieRegistry( Delimiter=>"/" );
use Win32API::File qw(CreateFile DeviceIoControl :FILE_SHARE_ :Misc);

##**************************************************************************
## EXTERNAL FUNCTIONS (WINDOWS API)
##**************************************************************************
sub IOCTL_NDIS_QUERY_GLOBAL_STATS () { 0x17 << 16 | 2 };
sub OID_802_3_PERMANENT_ADDRESS   () { 0x01010101 };
sub OID_802_3_CURRENT_ADDRESS     () { 0x01010102 };

##**************************************************************************
## STATIC VARIABLES (HIE::OIDFactory is singleton)
##**************************************************************************
my $singleton;

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $arc, $sequence_base) = @_;
	
	$arc =~ /^[\.|\d]+$/ || die __PACKAGE__.": invalid arc ($arc)";
	if (! $singleton) {
		my $self = {};
		$self->{'Arc'} = $arc;
		$self->{'Mac'} = _get_mac();
		$self->{'Sequence'} = $sequence_base || 1;		
		$singleton = bless ($self, $class);
	}
	return $singleton;
}
##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## create
## -------------------------------------------------------------------------
sub create {
	$singleton || die __PACKAGE__.": no instance";
    return sprintf ("%s.%s.%s.%d",
		$singleton->{'Arc'},
		$singleton->{'Mac'},
		time(),
		$singleton->{'Sequence'}++);	
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## _get_mac
## -------------------------------------------------------------------------
sub _get_mac {
	my ($key, %values, $adapter);

	my $regkey = $Registry->{'HKEY_LOCAL_MACHINE/SOFTWARE/Microsoft/Windows NT/CurrentVersion/NetworkCards'};

	for my $key ( keys %{$regkey} ) {
		next unless( $key =~ /^\d+/ );
		$adapter = $regkey->{$key}->{'ServiceName'};
		last if ($adapter =~ /\S/);
	}

	my $handle = CreateFile("//./$adapter", 0, FILE_SHARE_READ(), [], OPEN_EXISTING(), 0, []);
	my $mac = _query_ndis($handle, OID_802_3_PERMANENT_ADDRESS())
		|| _query_ndis($handle, OID_802_3_CURRENT_ADDRESS());

	return $mac;
}

## -------------------------------------------------------------------------
## _query_ndis
## -------------------------------------------------------------------------
sub _query_ndis {
    my ($handle, $address) = @_;
    my $count = 0;
    my $buffer = "\0" x 10;

    DeviceIoControl($handle,
                    IOCTL_NDIS_QUERY_GLOBAL_STATS(),
                    pack("L", $address), 0,
                    $buffer, length($buffer),
                    $count,
                    [] );
	return join "", unpack("C*", $buffer);
}

1;
__END__
=head1 NAME

FWx::OIDFactory - The factory method creates OID based on the arc (the root OID)
of the organization.

=head1 SYNOPSIS

use HIE::OIDFactory;

my $arc = "1.3.6.1.4.1.23279";
eval {
	my $oid_factory = HIE::OIDFactory->new($arc);
	my $oid = $oid_factory->create();
};

=head1 DESCRIPTION

This example presents a OID generated for a specific organization:

1.3.6.1.4.1.23279.24169525123176.1264309093.5001

The organization arc is 1.3.6.1.4.1.23279, identifies PICIS, Inc, provided by IANA.
The remaining components of the suffix relate to the identification of a specific
object (a document, for instance):

- 24169525123176: 802.3 MAC Address (18-A9-05-FB-17-B0)
- 1264309093: Perl epoch number.
- 5001: Monotonically increasing sequence number

Although the algorithm in this class is defined, it's not encouraged to interpret
the OID for the semantics.

=head1 REFERENCE

=item 1. IHE IT Infrastructure Technical Framework, Vol. 2x, Appendix B,
		 Aug-10-2009, P8-10

=item 2. ISO/IEC 8824-1 Abstract Syntax Notation One (ASN.1), Dec-15-2008

=item 3. ISO/IEC 9834-3 Procedures for the operation of OSI Registration Authorities,
         Dec-15-2008

=over

=head1 METHODS

=item HIE::OIDFactory->new

The HIE::OIDFactory constructor.

The constructor takes the organization arc as argument. When the product has been
deployed to a hospital, the value shall be the arc of the hospital provided by IANA,
e.g. arc 1.3.6.1.4.1.18669 identifies Memorial Hermann Healthcare System.

This class will not work properly if there is no ethernet card installed in the
computer. The constructor will die if encounters such a unrecoverable exception.

=item HIE::OIDFactory->create

Create a unique OID based with the organization arc prefix.

According to Reference 1, OIDs shall not exceed 64 total characters, including
the digits of each component and separators between components.

=head1 NOTES

This package is designed to run on Microsoft Windows only (Windows 2000 Professional
or later).

=cut