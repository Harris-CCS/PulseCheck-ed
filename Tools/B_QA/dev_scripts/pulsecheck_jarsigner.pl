use strict;
use warnings;
use Term::ReadKey;
use Cwd;
use File::Copy;
use Data::Dumper;

##############################################################################################
##############################################################################################
##                                                                                          ##
## Step 1. Obtain a PFX file (this contains the public+private keypair)                     ##
##                                                                                          ##
## Step 2. Verify the PFX file has the full certificate chain                               ##
##                                                                                          ##
## Step 3. Obtain the alias in the PFX file (it will be near the top of running             ##
##         -list and will be ALIAS NAME: "this-is-the-alias")                               ##
##                                                                                          ##
## Step 4. Sign the jar file(s)                                                             ##
##                                                                                          ##
## Step 5. Verify the jar file is signed correctly                                          ##
##                                                                                          ##
##############################################################################################
##############################################################################################




# Make sure we have the java path to call these java tools (ie. jdk installed)
unless (defined $ENV{'JAVA_HOME'}) {
  die "Need to install jdk or add environment variable JAVA_HOME that points to jdk path";
}


my $keytool   = "\"$ENV{'JAVA_HOME'}\\bin\\keytool\"";    # Keytool for managing keys
my $jarsigner = "\"$ENV{'JAVA_HOME'}\\bin\\jarsigner\"";  # Jarsigner to sign the actual jars
my $jar       = "\"$ENV{'JAVA_HOME'}\\bin\\jar\"";        # Jar command to create jar files




my $options = {};


_process_arguments();




unless (defined $options->{'keystore'}){
  $options->{'keystore'} = get_user_input("Enter the keystore (.pfx) path [relative or absolute]");
}

unless (defined $options->{'password'}) {
  $options->{'password'} = get_user_input("Enter the keystore password", 1);
}

unless (defined $options->{'alias'}) {
  $options->{'alias'} = get_user_input("Enter the key alias or 0 to find it");
}

if ($options->{'alias'} eq '0') {
  get_alias();
}

unless (defined $options->{'sourceDirectory'}) {
$options->{'sourceDirectory'} = get_user_input("Enter the source directory path [or . for current directory]");
}

if ($options->{'sourceDirectory'} eq '.') {
  $options->{'sourceDirectory'} = getcwd();
}

$options->{'targetDirectory'} = get_user_input("Enter the target directory path [absolute path]");



opendir (my $source_dh, $options->{'sourceDirectory'}) || die "Can't open $options->{'sourceDirectory'}: $!";

my $file;
while ($file = readdir $source_dh) {
  if ($file !~ /\.jar$/) {
    next;
  }

  sign_jar($options->{'sourceDirectory'} . "\\" . $file);
  verify_jar($options->{'sourceDirectory'} . "\\" . $file);
  copy_file($file);
}








sub sign_jar {
  my $filename = shift;


  my @result = `$jarsigner -storetype pkcs12 -keystore $options->{'keystore'} -storepass $options->{'password'} $filename "$options->{'alias'}"`;



}


sub verify_jar {
  my $filename = shift;
  my @result = `$jarsigner -verify -verbose -certs $filename`;

  for my $line (@result) {
    if ($options->{'verbose'}) {
      print $line;
    }

    if ($line =~ /^jar verified\.\s+/) {
      print "[OK]\tjar verified\n" + ("-" * 25);
      return;
    }
  }

  print "[FAILED] jar not verified $filename";

}



sub copy_file {
  my $file = shift;

  if ($options->{'sourceDirectory'} eq $options->{'targetDirectory'}) {
    return;
  }

  copy($options->{'sourceDirectory'} . "\\" . $file, $options->{'targetDirectory'} . "\\" . $file) 
      or die "[FAILED] copy $options->{'sourceDirectory'}\\$file\t$options->{'targetDirectory'}\\$file\n\t$!";

}




sub get_alias {

  print "Running command:\n\t $keytool -list -storetype pkcs12 -keystore $options->{'keystore'}\n";

  my @result = `$keytool -list -storetype pkcs12 -keystore $options->{'keystore'}`; 
  for my $line (@result) {

    if ($line =~ /^Alias name: ([\S]+)$/) {
      my $alias = $1;
      $alias =~ s/^\s+|\s+$//; # trim the alias to make sure its 1 string no spaces
      $options->{'alias'} = $1;
      print "Got alias: $options->{'alias'}";
      last;
    }

  } 

}


sub get_user_input {
    
    my $message = shift;
    my $hide_input = shift;

    my $input;

    print $message . "\n> ";
    if (defined $hide_input) {

      ReadMode 'noecho';
      $input = ReadLine;
      ReadMode 'normal';
      print "\n";

      chomp $input;
      return $input;

    }

    $input = <STDIN>;
    
    chomp $input;
    return $input;

}


# Converts the command line arguments from -flag value or -flag v1 v2 v3...
# Into the form of $arg{flag} = values
sub _process_arguments {

  my @arguments = @ARGV; # Make a copy in case some other program or module needs future access to ARGV

  while (my $arg = shift @arguments){
    # Check if arg is flag or not
    if ($arg =~ /[\-]{1,2}[\w]+$/i){
        # Get any and all values until the next flag
        while (my $value = shift @arguments){
            # Value is a flag, put it back into arguments array
            if ($value =~/^[\-]{1,2}[\w]+$/i){
              my $new_arg = $arg;
              $new_arg =~ s/^\-+//;
              $options->{$new_arg} = ''; # Allow for value-less flags
              unshift (@arguments, $value);
              last;
            }
            $arg =~ s/^\-+//;
            $options->{$arg} = $value;
        }
    }
  }

}