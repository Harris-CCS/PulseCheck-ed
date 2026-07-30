# WARNING: this file is generated, do not edit
# generated on Sun Dec 16 17:31:05 2012
# 01: C:/Perl/site/lib/Apache/TestConfig.pm:961
# 02: C:/Perl/site/lib/Apache/TestConfig.pm:979
# 03: C:/Perl/site/lib/Apache/TestConfigPerl.pm:253
# 04: C:/Perl/site/lib/Apache/TestConfig.pm:605
# 05: C:/Perl/site/lib/Apache/TestConfig.pm:621
# 06: C:/Perl/site/lib/Apache/TestConfig.pm:1631
# 07: C:/Perl/site/lib/Apache/TestRun.pm:502
# 08: C:/Perl/site/lib/Apache/TestRunPerl.pm:107
# 09: C:/Perl/site/lib/Apache/TestRun.pm:713
# 10: C:/Perl/site/lib/Apache/TestRun.pm:713
# 11: t/TEST:28

BEGIN {
    for my $file (qw(modperl_inc.pl modperl_extra.pl)) {
        eval { require "conf/$file" } or
            die if grep { -e "$_/conf/$file" } @INC;
    }

    if (($ENV{HARNESS_PERL_SWITCHES}||'') =~ m/Devel::Cover/) {
        eval {
            # 0.48 is the first version of Devel::Cover that can
            # really generate mod_perl coverage statistics
            require Devel::Cover;
            Devel::Cover->VERSION(0.48);

            # this ignores coverage data for some generated files
            Devel::Cover->import('+inc' => 't/response/',);

            1;
        } or die "Devel::Cover error: $@";
    }

}

1;
