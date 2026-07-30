using System;

namespace dotNet_perl_module
{
	/// <summary>
	/// simple class to test funcitonality of dotNET Perl module
	/// dynamically loading a class library
	/// </summary>
	public class dotNET_perl_module_test
	{
		public dotNET_perl_module_test() {}

		public string echo(string input)
		{
			return(input);
		}

		public static string static_method()
		{
			return("static method");
		}
	}
}
