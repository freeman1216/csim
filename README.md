### Simple cache simulator written in thumb2 asm 

Implements direct mapped and bitPLRU based set associative caches 
(to get direct mapped just input 0 when asked for number of ways) 

Made for stm32f411ce
Output is on USART1

i = print current tags, r = restart the application, everything else is interpreted as an address

To build write
```shell
make
```
To flash (make sure openocd is installed) 
```shell
make flash
```

You can copy and use whatever you need 
