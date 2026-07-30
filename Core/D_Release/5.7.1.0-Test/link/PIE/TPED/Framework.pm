############################################################################
## NAMSPACE TPED::Framework
############################################################################
package TPED::Framework;

BEGIN {
    use Win32;
    my $path =  Win32::GetFullPathName($INC{'TPED/Framework.pm'});
   $path = substr($path, 0, rindex($path, '.pm'));
    unshift @INC, $path;
   $path = substr($path, 0, rindex($path, 'Framework'));
   unshift @INC, $path;
}

1;