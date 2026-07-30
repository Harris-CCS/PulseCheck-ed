import java.io.*;

class getenv {
	boolean windows=false;
	public String getenv(String id){
		//if(System.getProperty("os.name").toLowerCase().indexOf("windows") != -1){ windows=true; }
		//if(windows){ return(_pgetenv(id)); } else { return(_pgetenv("$"+id)); }
		return(_pgetenv(id));
	}
		private String _pgetenv(String key){ 
			String ret=""; int d=0;
			//System.err.println("debug:"+key);
			try{
			Runtime r = Runtime.getRuntime();
			Process p = r.exec("getenv.exe " + key);	    
			InputStream eis = p.getInputStream();
			while( (d= eis.read()) != -1 ) {ret=ret + (char)d;  }
			}
			catch(IOException e){ System.err.println("IO Error"); }
			return(ret);
		}
}