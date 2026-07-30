#
#
# package Update::Permissions
#
# 1. Get the permission level of the current user by querying active directory
# 2. Manage permissions of a user, and restrict pages depending on permissions
#
#
#
package Update::Permissions;
use strict;

use CGI;
use CGI::Cookie;
use Digest::SHA1 qw (sha1_hex);
use Update::Config;






use constant PERMISSION_ROLES => {  'ADMIN_ROLE'      =>  'EDPC_Update_Package_Admin',
                                    'DEVELOPER_ROLE'  =>  'EDPC_Update_Package_Developer',  
                                    'SUPPORT_ROLE'    =>  'EDPC_Update_Package_Support'
                                 };



# ARGUMENTS  - * session     [Session Object]
#                page_level  [default: unrestricted (but authenticated), else PERMISSIONS_* name]
sub new {

  my ($class, %args) = @_;

  my $self = {};

  $self->{'_session'   }  = $main::session;
  $self->{'_page_level'}  = $args{'page_level' } || 'unrestricted';

  $self->{'PERMISSIONS_ADMIN'     }   = 0;
  $self->{'PERMISSIONS_DEVELOPER' }   = 0;
  $self->{'PERMISSIONS_SUPPORT'   }   = 0;




  bless $self, $class;
  $self->_init();

  return $self;

}



# Initialize permissions 
sub _init {
  my ($self) = @_;

  $self->_load_permissions();
  $self->_check_permissions();

  if ($self->{'PERMISSIONS_SUPPORT'}) {
    $self->get_session()->set('username', 'edpctasks');
  }
  


    
}



# Accessors ------------------------------------------------------------------------

sub get_session {
  my $self = shift;
  return $self->{'_session'};
}






# Mutators -------------------------------------------------------------------------





# -------------------------------------------------------------------------------
# Static Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------






  


# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Return the permission group name
# ARGUMENTS  - name [ADMIN, DEVELOPER, SUPPORT]
sub get_permission_name {
  my ($self, $name) = @_;
  return PERMISSION_ROLES->{ $name . '_ROLE' };
}





# Check if the current user is a support member
# ARGUMENTS  - None
sub is_support {
  my ($self) = @_;
   return $self->{'PERMISSIONS_SUPPORT'};
}


# Return the name of the permission for the user
# ARGUMENTS  - None
sub get_user_permission_name {
  my $self = shift;

  if ($self->{'PERMISSIONS_ADMIN'}) {
    return 'PERMISSIONS_ADMIN';
  }

  if ($self->{'PERMISSIONS_DEVELOPER'}) {
    return 'PERMISSIONS_DEVELOPER';
  }

  if ($self->{'PERMISSIONS_SUPPORT'}) {
    return 'PERMISSIONS_SUPPORT';
  }
}






# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------


# Determine if the user has permissions to access this page
# ARGUMENTS  - None
sub _check_permissions {
  my ($self) = @_;

  # Check if the permissions level is set to unrestricted
  if ($self->{'_page_level'} eq 'unrestricted') {
    return;
  }

  # _page_level is equal to PERMISSIONS_*
  if ($self->{ $self->{'_page_level'} } == 1) {
    return;
  }

  # Admin can access any page
  if ($self->_is_admin) {
    return;
  }

  # No permissions for this page
  $self->_permissions_error();
}





# Check if the current user is an admin
# ARGUMENTS  - None
sub _is_admin {
  my ($self) = @_;

  return $self->{'PERMISSIONS_ADMIN'};
}














# Check if the permissions are in the session already, load them otherwise run 
#    active directory query
# ARGUMENTS  - None
sub _load_permissions {
  my ($self) = @_;

  my @permissions = qw (PERMISSIONS_SUPPORT PERMISSIONS_DEVELOPER PERMISSIONS_ADMIN);

  for my $permission (@permissions){
    my $permission_level = $self->get_session()->get($permission);

    if (!defined $permission_level) {
      
      $self->_query_permissions();
      return;
    } 

    $self->{$permission} = $permission_level;
  }

}






# Invalid Permissions or not logged in, invalidate user session
sub _permissions_error {
  my $self = shift;
  # TODO: log relevant information
  
  $self->get_session()->logout();

}






# Run powershell script and determine which group the account is part of
#   Depending on the script result set the permissions accordingly
# [NOTE] Future permission additions should be placed in order of rank else 
#   the permissions will not work properly in case a user is in multiple groups by accident
sub _query_permissions {
  my $self = shift;

  # Script and Powershell locations
  my $script = SCRIPT_ROOT.'active_directory_membership_check.ps1';
  my $powershell = 'C:\windows\system32\WindowsPowerShell\v1.0\powershell.exe';


  my $username = $self->get_session->get('username');


  my $admin_group     = PERMISSION_ROLES->{ 'ADMIN_ROLE'     };
  my $developer_group = PERMISSION_ROLES->{ 'DEVELOPER_ROLE' };
  my $support_group   = PERMISSION_ROLES->{ 'SUPPORT_ROLE'   };


  my @results = `$powershell -NoProfile -ExecutionPolicy Bypass -File $script $username $admin_group`;


  if ($results[0] =~ /^1\s*$/) {


    $self->get_session()->set('PERMISSIONS_ADMIN'    , 1);
    $self->get_session()->set('PERMISSIONS_DEVELOPER', 0);
    $self->get_session()->set('PERMISSIONS_SUPPORT'  , 0);

    $self->{'PERMISSIONS_ADMIN'     }   = 1;

    return;
  }

  @results = `$powershell -NoProfile -ExecutionPolicy Bypass -File $script $username $developer_group`;


  if ($results[0] =~ /^1\s*$/) {

    $self->get_session()->set('PERMISSIONS_ADMIN'    , 0);
    $self->get_session()->set('PERMISSIONS_DEVELOPER', 1);
    $self->get_session()->set('PERMISSIONS_SUPPORT'  , 0);

    $self->{'PERMISSIONS_DEVELOPER' }   = 1;

    return;
  }

  $self->get_session()->set('PERMISSIONS_ADMIN'    , 0);
  $self->get_session()->set('PERMISSIONS_DEVELOPER', 0);
  $self->get_session()->set('PERMISSIONS_SUPPORT'  , 1);


  $self->{'PERMISSIONS_SUPPORT'   }   = 1;
  return;
}



sub DESTROY {
  my $self = shift;

}



1;
