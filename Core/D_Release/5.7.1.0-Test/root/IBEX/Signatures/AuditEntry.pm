package IBEX::Signatures::AuditEntry;

use strict;
use IBEX::Time;

## Method: new
##
## Purpose: Create a new IBEX::Signatures::AuditEntry object
##
## Parameters: db   - database handle
##             ibex - ibex # for patient
##             user - user who has to sign an entry for this patient
##             site - site for user and patient
##             
##
## Returns: a new IBEX::Signatures::AuditEntry object or, if the parameters
##            are incorrect dies
sub new {

	my ($class, $args) = @_;


	my $self = {};

	$self->{'db'} = $args->{'db'} or die "Need database access";
	$self->{'ibex'} = $args->{'ibex'} or die "Need ibex";
	$self->{'user'} = $args->{'user'} or die "Need user";
	$self->{'site'} = $args->{'site'} or die "Need site";

	bless $self, $class;


	return $self;
}

## Method: save
##
## Purpose: Add a new sigaud entry for tracking what users have unsigned chart entries
##
## Parameters: None
##
## Returns: 1 if successfully entered, 0 otherwise
sub save {
	my $self = shift;

	if (!$self->_is_unique_entry()) {
		return 1;
	}

	my $current_time = IBEX::Time::timestamp();

	my $sql = "INSERT INTO sigaud
			   (ibex, usr, site, chgdate)
			   VALUES(?, ?, ?, ?)
			";

    my $result = $self->{'db'}->execute($sql, $self->{'ibex'}, $self->{'user'}, $self->{'site'}, $current_time);

    if ($result) {
    	return 1;
    } else {
    	return 0;
    }
}

## Method: delete
##
## Purpose: Remove sigaud entry for tracking what users have unsigned chart entries
##
## Parameters: None
##
## Returns: 1 if successfully entered, 0 otherwise
sub delete {
	my $self = shift;

	my $sql = "DELETE FROM sigaud
			   WHERE ibex = ?
			   AND usr = ?
			   AND site = ?
			";

    my $result = $self->{'db'}->execute($sql, $self->{'ibex'}, $self->{'user'}, $self->{'site'});

    if ($result) {
    	return 1;
    } else {
    	return 0;
    }
}


## Method: _is_unique_entry
##
## Purpose: Make sure the entries are unique for ibex/user/site in the table
##
## Parameters: None
##
## Returns: 1 if no entry exists, 0 otherwise
sub _is_unique_entry {
	my $self = shift;

	my $sql = "SELECT usr
			   FROM sigaud
			   WHERE ibex = ?
			   AND usr = ?
			   AND site = ?";

	my $result = $self->{'db'}->select_row($sql, $self->{'ibex'}, $self->{'usr'}, $self->{'site'});

	if ($result && defined $result->{'usr'}) {
		return 0;
	} else {
		return 1;
	}
    
}



1;