#!/usr/bin/perl -w
use strict;

my @certificates;
push @certificates, 'UnitedHealthGroupIssuingCA3.cer';
push @certificates, 'UnitedHealthGroupCA.cer';
push @certificates, 'AddTrustExternalCARoot.cer';
push @certificates, 'COMODOHigh-AssuranceSecureServerCA.cer';
push @certificates, 'UTN-DATACorpSGC.cer';


open(CACHE, ">", "cache.cer") || die "Cannot create file cache.cer";
foreach my $certificate (@certificates) {
    open (CERTIFICATE, "<", $certificate) || die "Cannot open certificate: $certificate";
    while(<CERTIFICATE>) {
        print CACHE $_;
    }
    close CERTIFICATE;
}
close CACHE;





