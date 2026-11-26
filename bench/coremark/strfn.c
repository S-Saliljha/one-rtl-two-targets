typedef unsigned int size_t;
void *memcpy(void *d, const void *s, size_t n){char*a=d;const char*b=s;while(n--)*a++=*b++;return d;}
void *memset(void *d, int c, size_t n){char*a=d;while(n--)*a++=(char)c;return d;}
size_t strlen(const char*s){const char*p=s;while(*p)p++;return p-s;}
