#test the safe_sql routine in IBEX::DB

use Test::More tests => 85;
use lib('..');
use_ok('IBEX::DB');

@TRAP_SP = (
	'xp_cmdshell',
	' xp_thingy',
	' sp_thing',
	'sp_badthing(',
	"xp_badthing(",
	"sp_bad thing'",
	"xp_bad_thing'",
	'sp_ting '
);

foreach my $ai (@TRAP_SP){
	eval{ IBEX::DB::safe_sql($ai); };
	ok($@ =~ /Suspect Stored Proc/, "trap stored procedure check: $ai");
}

foreach my $ai (@TRAP_SP){
	eval{ IBEX::DB::safe_sql(uc($ai)); };
	ok($@ =~ /Suspect Stored Proc/, "uc trap stored procedure check: $ai");
}

@NO_TRAP_SP = (
	'columnsp_and_another',
	'dataxp_thing',
	'xp_clinical_text',
	'xp_clinical_text_xref'
);
foreach my $ai (@NO_TRAP_SP){
	eval{ IBEX::DB::safe_sql($ai); };
	ok(! $@, "no die on no trap stored procedure: $ai");
	ok($@ !~ /Suspect Stored Proc/, "no trap stored procedure check: $ai");
}

foreach my $ai (@NO_TRAP_SP){
	eval{ IBEX::DB::safe_sql(uc($ai)); };
	ok(! $@, "no die on uc no trap stored procedure: $ai");
	ok($@ !~ /Suspect Stored Proc/, "uc no trap stored procedure check: $ai");
}

my $db = IBEX::DB->create();

@TRAP_KW = (
	'dbcc',
	'exec',
	'alter',
	'drop table org',
	'exec very bad thing',
	'drop table',
	'drop database',
	'alter table 11 char(4) not null'
);

foreach my $kw (@TRAP_KW){
	eval{ IBEX::DB::safe_sql($kw) };
	ok($@ =~ /Unsafe keywords/,"trap unsafe keywords $kw");
	eval{ $db->safe_sql($kw) };
	ok($@ =~ /Unsafe keywords/,"OO call trap unsafe keywords $kw");
}

foreach my $kw (@TRAP_KW){
	eval{ IBEX::DB::safe_sql(uc($kw)) };
	ok($@ =~ /Unsafe keywords/,"uc trap unsafe keywords $kw");
}

@NO_TRAP_KW = (
	"this is data 'that I create to see if this is safe'",
	"this is data 'that I exec to see if this is safe'",
	"this is data 'that I dbcc to see if this is safe'",
);

foreach my $kw (@NO_TRAP_KW){
	eval{ IBEX::DB::safe_sql($kw) };
	ok(! $@, "no die on no trap unsafe keywords: $kw");
	ok($@ !~ /Unsafe keywords/,"no trap unsafe keywords $kw");
}

foreach my $kw (@NO_TRAP_KW){
	eval{ IBEX::DB::safe_sql(uc($kw)) };
	ok(! $@, "no die on uc no trap unsafe keywords: $kw");
	ok($@ !~ /Unsafe keywords/,"uc no trap unsafe keywords $kw");
}


@TRAP_DKW = (
	'select 1 from g delete from f',
	"update thing set f='j' WHERE update k set w = '34'"
);

foreach my $kw (@TRAP_DKW){
	eval{ IBEX::DB::safe_sql($kw) };
	ok($@ =~ /Double keywords/,"trap double keywords $kw");
}

foreach my $kw (@TRAP_DKW){
	eval{ IBEX::DB::safe_sql(uc($kw)) };
	ok($@ =~ /Double keywords/,"uc trap double keywords $kw");
}

@NO_TRAP_DKW = (
	"update k set y = 'delete from z'",
	"select 1 from g 'delete from f'"
);

foreach my $kw (@NO_TRAP_DKW){
	eval{ IBEX::DB::safe_sql($kw) };
	ok(! $@, "no die on no trap double keywords: $kw");
	ok($@ !~ /Double keywords/,"no trap double keywords $kw");
}

foreach my $kw (@NO_TRAP_DKW){
	eval{ IBEX::DB::safe_sql(uc($kw)) };
	ok(! $@, "no die on no trap double keywords: $kw");
	ok($@ !~ /Double keywords/,"uc no trap double keywords $kw");
}

@TRAP_PROHIBIT = (
	"select * from drs --something sneeky",
		
);
foreach my $tp (@TRAP_PROHIBIT){
	eval{ IBEX::DB::safe_sql($tp); };
	ok($@ =~ /Prohibited characters/,"check for prohibited characters (i.e. comment characters)");
}

@TRAP_PROHIBIT_SINGLE_QUOTE = (
	"update thing set field='isn't this good data with a orphan single quote and --dashes--'  ",
);
foreach my $tp (@TRAP_PROHIBIT_SINGLE_QUOTE){
	eval{ IBEX::DB::safe_sql($tp); };
	ok($@ =~ /Prohibited characters/ && $@ =~ /syntax error in the original SQL statement/,"check for prohibited characters with orphan single quote... look for special message");
}

#the following array should succeed
@GOOD_SQL = (
	"update drs SET val='--something sneeky'",
	"update thing set field='isn't this good data with a orphan single quote'  ",
);

foreach my $sql (@GOOD_SQL){
	eval{ IBEX::DB::safe_sql($sql); };
	if(! ok(! $@, "no die \@GOOD_SQL: $sql")){
		diag($@);
	}
}

