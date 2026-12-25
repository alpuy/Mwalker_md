/* espia.c: funciones anadidas a Genesis Plus GX para leer su estado y vigilar al 68000 desde Python (test/md.py).
   Va en core/debug/ y se compila con HOOK_CPU=1: test/espia/compila.sh */
#include "shared.h"
#include "cpuhook.h"
#include <string.h>
int esp_sub;unsigned esp_anillo[4096],esp_n;unsigned esp_cic[0x100000];int esp_on;unsigned esp_mal[64][3],esp_nm;static unsigned up;static int uc;unsigned esp_cov[0x100000/32];
static unsigned vig_a=~0u,vig_b;unsigned vig_log[256][4],vig_n;
static void gancho(hook_type_t t,int w,unsigned a,unsigned v){
  if(t==HOOK_M68K_E){esp_anillo[esp_n++&4095]=a;esp_cov[(a&0x1fffff)>>6]|=1u<<((a>>1)&31);
    if(esp_on){int d=m68k.cycles-uc;if(d>0&&d<20000)esp_cic[(up>>1)&0xfffff]+=d;uc=m68k.cycles;up=a;}
    if(a>=0x400000&&a<0xff0000&&esp_nm<64){esp_mal[esp_nm][0]=1;esp_mal[esp_nm][1]=a;esp_mal[esp_nm++][2]=up;}}
  else if(t==HOOK_M68K_W){
    if(((a>=0x400000&&a<0xa00000)||(a>=0xc00020&&a<0xff0000)||(a<0x400000&&!esp_sub))&&!(esp_sub&&esp_anillo[(esp_n-1)&4095]>=0x84000)&&esp_nm<64){esp_mal[esp_nm][0]=2;esp_mal[esp_nm][1]=a;esp_mal[esp_nm++][2]=esp_anillo[(esp_n-1)&4095];}
    if(a>=vig_a&&a<vig_b&&vig_n<256){vig_log[vig_n][0]=a;vig_log[vig_n][1]=v;vig_log[vig_n][2]=esp_anillo[(esp_n-1)&4095];vig_log[vig_n++][3]=w;}}
}
void retro_esp_ini(void){set_cpu_hook(gancho);}
void retro_esp_vigila(unsigned a,unsigned b){vig_a=a;vig_b=b;vig_n=0;}
void*retro_esp(int i){switch(i){case 0:return vram;case 1:return cram;case 2:return vsram;case 3:return reg;case 4:return m68k.dar;case 5:return &m68k.pc;case 6:return esp_anillo;case 7:return &esp_n;case 8:return esp_cic;case 9:return &esp_on;case 10:return esp_mal;case 11:return &esp_nm;case 12:return esp_cov;case 13:return vig_log;case 14:return &vig_n;case 15:return zram;case 16:return work_ram;case 17:return &m68k.cycles;case 23:return &esp_sub;case 18:return scd.prg_ram;case 19:return scd.word_ram_2M;case 20:return &s68k.pc;case 21:return &scd.pcm_hw;case 22:return &s68k.cycles;}return 0;}
