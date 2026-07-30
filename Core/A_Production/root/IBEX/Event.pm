## Package: IBEX::Event
##
## Purpose: Log various events
##
## Methods: log
##          medication_authentication_failure
##          medication_authentication_success
##
## Tests: IBEX_Event.t
package IBEX::Event;
use strict;

use IBEX::DB;
use IBEX::Time;

## Method: log
##
## Purpose: Log an event
##
## Parameters: 0 - user who did the event
##             1 - site of the event
##             2 - program reporting event
##             3 - Event type: A=Login, B=duplicate login with same userid, C=not logged in, D=data server failed, E=unhandled exception, F=data write failed, G=not authorized, I=multiple active session for same user, K=parameter fault, M=Logout, N=Password Change, P=Password failure, Q=Account locked, R=proximity badge logout, S=Account created, T=time out, U=forged cookie, V=failed fax, W=Account inactivated, X=Barcode/Medication cross-reference exception\
##             4 - Fax server job number
##             5 - Fax destination from address book
##             6 - Detailed explanation of the above status
##
## Returns: None
sub log {
  my ( $user, $site, $ref, $status, $faxjob, $faxkey, $reason ) = @_;
  my $dbh     = IBEX::DB->allocate();
  my $SYSDATE = IBEX::Time::timestamp();
  my $SYSDAY  = ( localtime )[6];
  my $refer = substr( $ENV{ 'REDIRECT_HTTP_REFERER' } || $ENV{ 'HTTP_REFERER' }, 0, 255 );  
  
  ## default values that can't be null
  my $ip = $ENV{'REMOTE_ADDR'} || '';
  $faxjob ||= 0;
  $faxkey ||= 0;
  
  my $sql = 'INSERT INTO logg(usr, logdate, logday, site, ref, status,
                               ip, faxjob, faxkey, reason, refer)
                       VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
  
  $dbh->execute($sql, $user, $SYSDATE, $SYSDAY, $site, $ref, $status, $ip, $faxjob, $faxkey, $reason, $refer);

  return;
}

## Method: authentication_failure
##
## Purpose: Log a failure on Medication Services or Prescriptions
##
## Parameters: 0 - an IBEX::DB object
##             1 - hash reference of data
##                 user - user who failed to authenticate
##                 ibex - ibex number of patient
##                 site - site of patient
##                 losecs - losecs of med ordered for patient
##                 action - action on Med Svc or Rx that failed ('hold', e.g.)
##                 type - "medsvc" or "rx"
##                 name - drug name
##
## Returns: Boolean indicating whether the failure was properly logged
sub authentication_failure {
  my $db = shift;
  my $data = shift;
  
  my $sql = 'insert into auth_failures(usr, site, date, ibex, losecs, action, type, name) values(?,?,?,?,?,?,?,?)';
  my $now = IBEX::Time::sql_datetime();
  
  ## Try to audit the failure, figuring that if we can't, it's because there was already a failure for that user, patient, and action
  unless ($db->execute($sql, $data->{'user'}, $data->{'site'}, $now, $data->{'ibex'}, $data->{'losecs'}, $data->{'action'}, $data->{'type'}, $data->{'name'})) {
    $sql = 'update auth_failures set date = ? where usr = ? and ibex = ? and losecs = ? and type = ?';
    unless ($db->execute($sql, $now, $data->{'user'}, $data->{'ibex'}, $data->{'losecs'}, $data->{'type'})) {
      IBEX::Utils::dtfl('Failed auth_failures insert/update', $db->error(), undef, $data->{'site'});
      return; 
    }
  }

  return 1;
}

## Method: authentication_success
##
## Purpose: Clear out a Med Svc or Prescriptions authentication failure
##
## Parameters: 0 - an IBEX::DB object
##             1 - hash reference of data
##                 user - user who failed to authenticate
##                 ibex - ibex number of patient
##                 site - site of patient
##                 losecs - losecs of med ordered for patient
##                 action - action on Med Svc or Rx that failed ('hold', e.g.)
##                 type - "medsvc" or "rx"
##
## Returns: Boolean indicating whether or not the SQL statement was valid
##
## Note: Trying to delete a failure that doesn't exist is totally legal to do
sub authentication_success {
  my $db = shift;
  my $data = shift;
  
  my $sql = 'delete from auth_failures where usr = ? and ibex = ? and losecs = ? and site = ? and action = ? and type = ?';
  
  ## Clear the failures from the table for the user, patient, med, and action
  ## Remember that a good SQL statement which deletes zero rows will return 0E0
  unless ($db->execute($sql, @{$data}{ 'user', 'ibex', 'losecs', 'site', 'action', 'type' })) {
    require IBEX::Utils;
    IBEX::Utils::dtfl($sql . " params = [$data->{'user'}, $data->{'ibex'}, $data->{'losecs'}, $data->{'action'}, $data->{'type'}]", $db->error(), undef, $data->{'site'});
    return; 
  }

  return 1;
}

1;