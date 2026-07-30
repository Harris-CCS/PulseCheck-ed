#!/usr/bin/perl

use strict;
use warnings;

#use IO::CaptureOutput qw/capture/;
use IPC::Open3; 

use lib './lib';

use MIME::Lite;
use Builder::Config;
use Intersys::PERLBIND;
use File::Temp qw/tempdir/;
use Time::localtime;
use Getopt::Long;
use Pod::Usage;
use File::Copy;

# html email background colors
use constant {
    BG_COLOR_BLANK => '#ffffff',
    BG_COLOR_CHANGES => '#ff7733', 
    BG_COLOR_COMMENT => '#4d4dff',
    BG_COLOR_DEFAULT => '#4db8ff',
    BG_COLOR_FILES => '#4db8ff',
    BG_COLOR_USER => '#001f33',
    FAILURE => 1,
    SUCCESS => 0,
};

my $no_merges = 0;
my $branch;
my $help;
my $force;
my $no_mail;
my $patch;

&GetOptions( 'b|branch=s'  => \$branch,
             'f|force'     => \$force,
             'h|help|?'    => \$help,
             'nm|nomail'   => \$no_mail,
             'p|patch=s'     => \$patch,
	         'xm|nomerges' => \$no_merges, );

if( $help || !$branch || ( $patch && $patch !~/[a-z]+/i ) ){

    pod2usage( -exitstatus => 0, -verbose => 1 );
}

my $exclude_merges = '';

if( $no_merges ) {
    $exclude_merges = '--no-merges';
}


my $version = get_version( $branch );

print "Version: $version\n";

# version specifies which namespace to load into
my $healthshare_settings = {
    'url'      => "localhost[56774]:$version",
    'user'     => '_SYSTEM',
    'password' => 'suspect1',
};

my $email_settings = {
    From => 'cbrowne@picis.com',
    To => 'dvose@picis.com,cbrowne@picis.com,chenson@picis.com',
    SMTP => 'mail.harriscomputer.com',
    ErrorTo   => 'dvose@picis.com,cbrowne@picis.com,chenson@picis.com', 
    NoBuildTo =>  'dvose@picis.com,cbrowne@picis.com,chenson@picis.com',
};

our $original_branch = get_current_branch();

# Checkout branch
if ( git_checkout( $branch ) ){
    exit FAILURE();
}

# Fetch latest branches
if ( git_fetch() ){ 
    exit FAILURE();
}

# Pull down latest changes
if ( git_pull() ) {
    exit FAILURE();
}

my $git_base_dir = 'C:\git';
my $git_ensemble_repo = "$git_base_dir\\ensemble";
my $version_dir = "$git_ensemble_repo\\builds\\$version";
my $build_dir = "$version_dir\\development";
my $builder_xml = "$version_dir\\Builder.xml";

my $config = Builder::Config->new();

my $result = $config->parse($builder_xml);

if ( $result eq Builder::Config::FAILURE ) {

    my $error = "Unable to read configuration file: $builder_xml\n";
    $error .= "The following errors have occurred:\n";
    $error .= join( "\n", @{ $config->errors() } );

    send_email(
        $email_settings->{ From },
        $email_settings->{ To },
        "ERROR: Unable to create new build from XML", $error
    );

    exit FAILURE();
}

my $latest_build = $config->build("TPV2-ED-BIDIRECT-DEV-")->get_last_build( $version );

if ( ! defined $latest_build ){

    my @info = ('No previous build found, creating new build');
    create_build( $config, \@info, $version, $version_dir, $patch );
}
else{

    # Format: YYYY-MM-DD hh:mm
    my $git_datetime = convert_timestamp( $latest_build->{ 'timestamp' } );

    #my $reset_cmd = "git -C $git_ensemble_repo reset --hard origin/$branch";
    my $commit_info_cmd = "git -C $git_ensemble_repo log $exclude_merges --after=\"$git_datetime\"  --stat --pretty=format:\"User: %cn committed %h on %cd %nComment: %s\"";
    my $commit_count_cmd = "git -C $git_ensemble_repo rev-list $exclude_merges --count $branch --after=\"$git_datetime\"";

    #my $reset = `$reset_cmd`;
    my $commit_count = `$commit_count_cmd`;
    my @commit_info = `$commit_info_cmd`;

    if ( $commit_count > 0 || $force ) {

       create_build( $config, \@commit_info, $version, $version_dir, $patch );
    }
    else {

        send_email(
          $email_settings->{ From },
          $email_settings->{ NoBuildTo },
          "No new check-ins since last build",
          "Commit count is zero since last build created on: $git_datetime"
        );
    }

}


sub create_build {
    my ( $config, $commits, $version, $version_dir, $patch ) = @_;

    # Connect to HealthShare/Ensemble database
    my $conn;
    my $database;
    eval {
      $conn = Intersys::PERLBIND::Connection->new( $healthshare_settings->{ url }, $healthshare_settings->{ user }, $healthshare_settings->{ password }, 0 );
      $database = Intersys::PERLBIND::Database->new($conn);
    };
  
    # If an error has occured, notify the users of the error and exit
    if ($@) {
      my $subject = sprintf("ERROR: Unable to connect to HealthShare (%s)", $healthshare_settings->{ url });
      send_error($subject, $@);
    }


    # Call PICISDEV.Utilities.CreateBuildsCaptureOutput() which is a wrapper
    # for PICIS.Installer.Builder.CreateBuilds() that captures all of the output to
    # a file.
    my $log_file = sprintf ('%s\build-log.txt', tempdir());
    my $status;
    eval {
      $status = $database->run_class_method(
        "PICISDEV.Utilities", "CreateBuildsCaptureOutput",
        $config->filename(),  $log_file
      );
    };

    if ($@) {
      send_error("ERROR: Unable to create build", "$status\n" . $@);
      exit FAILURE();
    }

    my $latest_build = $config->build("TPV2-ED-BIDIRECT-")->get_last_build( $version );

    my $subject = "BUILD AVAILABLE - $latest_build->{name}";

    my $build_path = $latest_build->{path};
    my $build_name = $latest_build->{name};

    # If patch option supplied, move the build into that directory
    if ( defined $patch ){

        $patch = uc $patch;

        my $patch_dir = "$version_dir\\Patch_$patch";

        unless( -d $patch_dir ){

            print "Creating new patch directory: $patch_dir\n";
            system "mkdir $patch_dir";
        }

        print "Moving build: $build_path into patch directory $patch_dir\n";
      	move($build_path,"$patch_dir\\$build_name");

        $build_path = "$patch_dir\\$build_name";

        update_instructions_file( $build_path );
    }

    my $body = send_html_email( $build_name, $build_path, $commits );

    send_email(
      $email_settings->{ From },
      $email_settings->{ To },
      $subject, 
      $body,
      $log_file
    );
}


sub get_version {

    my $branch = shift;

    my $version;

    if ( $branch =~m/FAIRMONT/i ){

        $version = 'Fairmont';
    }
    elsif ( $branch =~m/EDELWEISS/i ){

        $version = 'Edelweiss';
    }
    elsif ( $branch =~m/DURANGO/i ){

        $version = 'Durango';
    }
    elsif ( $branch =~m/COPPER/i ){

        $version = 'Copper';
    }
    elsif ( $branch =~m/BRECKINRIDGE/i ){

        $version = 'Breckinridge';
    }
    elsif ( $branch =~m/ASPEN/i ){

        $version = 'Aspen';
    }
   
    return $version;

}

sub send_email {

    my ( $from, $to, $subject, $data, $attachment ) = @_;

    if ( $no_mail ){
       return;
    }

    ### Create a new single-part message, to send a GIF file:
    my $msg = MIME::Lite->new(
        From    => $from,
        To      => $to,
        Subject => $subject,
        Data    => $data,
        Type     =>'text/html',
    );

    if ( defined $attachment ) {
      $msg->attach(
        Type        => 'TEXT',
        Path        => $attachment,
        Disposition => 'attachment'
      );
    }

    ### use Net:SMTP to do the sending
    #print $email_settings->{ SMTP };
    $msg->send('smtp',$email_settings->{ SMTP }, Debug=>1 );

}

sub send_error {
    my ($subject, $data) = @_;
   
    # Send Email
    send_email(
      $email_settings->{ From },
      $email_settings->{ ErrorTo },
      $subject, $data
    );
    
    print STDERR "#################### ERROR ####################\n";
    print STDERR "$subject\n";
    print STDERR "$data\n";
    
    exit FAILURE();
}


sub send_html_email {
    my ($build_name, $build_path, $commits) = @_;

    my $background = BG_COLOR_DEFAULT(); 

    my $font = 'font-family: <b>Calibri, Arial, Helvetica, sans-serif; font-size: 14px;';
    my $td = 'border-width: 1px; padding: 8px; border-style: solid; border-color: #d3d3d3;';

    my $message = sprintf( '<p style="%s">Build: %s</p>', $font, $build_name );
    $message
      .= sprintf(
    '<p style="%s">Location: %s',
    $font, $build_path );

    $message
      .= '<table cellspacing="0" cellpadding="10" border="0" style="border-collapse:collapse;">';
    foreach my $line ( @{ $commits } ) {


	if ( $line =~m/^User: / ){
            $background = BG_COLOR_USER();
	}
	elsif ( $line =~m/^Comment: / ){
	    $background = BG_COLOR_COMMENT();
	}
	elsif( $line =~m/^\s\d+\sfile|files\schanged/ ){

	    $background = BG_COLOR_CHANGES();
	}
	elsif( $line =~m/^\s+$/ ){
	    $background = BG_COLOR_BLANK();
	}
	else{
            $background = BG_COLOR_FILES();
        }

	if ( $line =~m/\s(pc-\d{5})\s/i ){
	    my $ticket = $1;	
	    my $uppercase_ticket = uc($ticket);
	    $line =~s/\s$ticket\s/ <a href="https:\/\/edpulsecheck\.atlassian\.net\/browse\/$uppercase_ticket" style="color:white">$uppercase_ticket<\/a> /;
	}

        $message .= sprintf(
        '<tr><td colspan="3" valign="center" style="background: 
%s; border-width: 1px; padding: 8px; border-style: solid; border-color: #001f33; font-family: Calibri, Arial, Helvetica, sans-serif; font-size: 16px; font-weight:bold; color: #ffffff;">%s</td></tr>',
        $background,$line
      );
    }
    $message .= '</table>';

    print "$message\n";

    return $message;
}

sub convert_timestamp {
    my $epoch = shift;

    my $datatime = localtime($epoch);

    return sprintf(
      '%04d-%02d-%02d %02d:%02d',
      $datatime->year + 1900,
      $datatime->mon + 1,
      $datatime->mday, 
      $datatime->hour,
      $datatime->min
    );

}

sub get_current_branch {

    my $current_branch = `git rev-parse --abbrev-ref HEAD`;

    chomp $current_branch;

    print "Current Branch: $current_branch\n";

    return $current_branch;
}

sub git_checkout {

    my $branch = shift;

    print "Executing: git checkout $branch\n";

    my $checkout_status = `git checkout $branch 2>&1`;

    if ( $checkout_status=~m/error/i ){

        print "Git Checkout Status: $checkout_status\n";
        print "A git checkout error occurred\n";
        print "Exiting...\n";
        return FAILURE(); 
    }

    my $current_branch = get_current_branch();

    return SUCCESS();
}

sub git_fetch {

    print "Executing: git fetch\n";

    my $fetch_status = system("git fetch");

    if ( $fetch_status ){
        print "Git Fetch Status: $fetch_status (Failure)\n";
        return FAILURE(); 
    }
    else{
        print "Git Fetch Status: $fetch_status (Success)\n";
    }

    return SUCCESS();
}

sub git_pull {

    print "Executing: git pull\n";

    my $pull_status = system("git pull");

    if ( $pull_status ){
        print "Git Fetch Status: $pull_status (Failure)\n";
        return FAILURE(); 
    }
    else{
        print "Git Pull Status: $pull_status (Success)\n";
    }

    return SUCCESS();
}

sub update_instructions_file {

    my $build_path = shift;

    my $instructions_file = "$build_path\\instructions.txt";

    open (FILE, '<', $instructions_file) or die "Can't open $instructions_file $!";

        chomp(my @lines = <FILE>);

    close FILE;

    my @new_instructions;

    foreach my $line ( @lines ){

        if( $line =~m/^Set vars\("SourceDirectory"\).*/ ){
            $line = "Set vars(\"SourceDirectory\") = \"$build_path\"";
        }

        push( @new_instructions, $line );
    }

    open (NEWFILE, '>', $instructions_file) or die "Can't open $instructions_file $!";

    foreach my $newline ( @new_instructions ){

        print NEWFILE "$newline\n";
    }

    close NEWFILE;  

}

=head1 NAME

	USAGE

=head1 SYNOPSIS

	Options:
		-b -branch            Git branch 
		-f -force             Force build to run 
		-h -help              Option help 
		-nm -nomail           Don't send email out 
        -p -patch             Place build in patch directory ( letter A-Z )
		-xm -nomerges         Exclude git merges when counting amount of commit differences since last build 


=head1 DESCRIPTION

	Further questions => Contact Interface Team

=cut


GetOptions( 'b|branch=s'  => \$branch,
            'f|force'     => \$force,
            'h|help|?'    => \$help,
            'nm|nomail'   => \$no_mail, 
            'p|patch'     => \$patch,
	        'xm|nomerges' => \$no_merges, );


END {

    if ( defined $original_branch ){

        print "Reverting Git branch to its original branch checkout state\n";
        print "Executing: git checkout $original_branch\n";

        my $checkout_status = `git checkout $original_branch 2>&1`;

        if ( $checkout_status=~m/error/i ){

            print "Git Checkout Status: $checkout_status\n";
            print "A git checkout error occurred\n";
            print "Please fix issue manually and revert the current git branch to the latest\n";
            print "Exiting...\n";
        }

        my $current_branch = get_current_branch();

        print "Build Script Complete\n";

    }
}

