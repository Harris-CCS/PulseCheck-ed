#include <process.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char* argv[]){
	if(getenv("IBEXJRE") != NULL) {
		_execl(getenv("IBEXJRE"), "java.exe", "-jar", argv[1],NULL);
	} else { fprintf(stderr, "%s\n", "javastub.exe: Environment variable IBEXJRE not set"); }
	fprintf(stderr, "%s\n", "exec fail");
	exit(1);
}