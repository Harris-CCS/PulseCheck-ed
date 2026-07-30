#This tests verifies taht every file in root that contains the string CLASSID also contains on the same line the wording 'clsid:'
#by omitting clsid: fromt he CLASSID attribute of an <OBJECT> tag, a bug was caused that caused the ActiveX control not to show.
use Test::More no_plan;

opendir(ROOT,'../');
foreach my $aprog(grep { /\.(?:ibx|pm|pl|mpex|tmpl)$/ } readdir(ROOT)){
	open(APROG, '../' . $aprog);
	my $line_num=0;
	while(<APROG>){
		$line_num++;
		chomp;
		if(/[^\.]CLASSID(\s+)?=/i){
			if(/\.dll/ || /\//){ next; }		#skip if the line contains these... it measn that the CLASSID does not require clsid: (.NET .dll)
			$CLASSID++;
			ok(/clsid:/i, "$aprog ($line_num)-- 'CLASSID' line also contains 'clsid:'    $_");
		}
	}
	close(APROG);
}
closedir(ROOT);

ok($CLASSID,"there should be some lines found with CLASSID in them");