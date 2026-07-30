while(<STDIN>){
	s/\</\&lt;/g;
	s/\>/\&gt;/g;
	print;
}