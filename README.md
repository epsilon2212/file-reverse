File Reversal
Implement in assembly a program freverse that reverses the contents of a file. The program is run with the command
./freverse file
where the parameter file is the name of the file to be reversed. If this file is shorter than two bytes, reversing it does not change its contents. The program should not have any built-in limit on the size of the file; in particular, it should work on files larger than 4 GiB. Care should be taken to ensure the program runs efficiently.
The program should use the following Linux system functions: sys_read, sys_write, sys_open, sys_close, sys_stat, sys_fstat, sys_lseek, sys_mmap, sys_munmap, sys_msync, sys_exit, and only these functions, although it does not of course have to use all of them.
The program should check the correctness of invocation and the proper execution of system functions (except for sys_exit). If the program is run without a parameter, with more than one parameter, with an invalid parameter, or if the execution of a system function fails, the program should terminate with code 1. In every case, the program should explicitly call sys_close for any file it opened before terminating.
