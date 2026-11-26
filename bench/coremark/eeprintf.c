#include <stdarg.h>
#include "coremark.h"
extern void uart_send_char(char c);
static void ps(const char*s){while(*s)uart_send_char(*s++);}
static void pn(unsigned long v,int base,int width,char pad,int neg){
  char b[34];int i=0;
  if(!v)b[i++]='0';
  while(v){int d=v%base;b[i++]=d<10?'0'+d:'a'+d-10;v/=base;}
  if(neg)b[i++]='-';
  while(i<width&&i<33)b[i++]=pad;
  while(i)uart_send_char(b[--i]);
}
int ee_printf(const char*f,...){
  va_list a;va_start(a,f);
  for(;*f;f++){
    if(*f!='%'){uart_send_char(*f);continue;}
    f++;char pad=' ';int w=0;
    if(*f=='0'){pad='0';f++;}
    while(*f>='0'&&*f<='9')w=w*10+*f++-'0';
    while(*f=='l')f++;
    switch(*f){
      case 'd':case 'i':{long v=va_arg(a,int);if(v<0)pn(-v,10,w,pad,1);else pn(v,10,w,pad,0);break;}
      case 'u':pn(va_arg(a,unsigned),10,w,pad,0);break;
      case 'x':pn(va_arg(a,unsigned),16,w,pad,0);break;
      case 'c':uart_send_char((char)va_arg(a,int));break;
      case 's':ps(va_arg(a,char*));break;
      case '%':uart_send_char('%');break;
      default:uart_send_char('?');
    }
  }
  va_end(a);return 0;
}
