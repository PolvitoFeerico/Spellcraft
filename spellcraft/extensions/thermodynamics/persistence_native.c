/* V41: native SCTHERM2 appendix, tied to the lifetime of one image.
 * No Lua on native workers. Never serialize pointers, tickets or runtime IDs.
 * The registry lock is never held across game virtuals or the native writer.
 */
typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;
typedef struct {u32 index,material_class_direction,t_lo,t_hi,l_lo,l_hi;} thermal_record;
typedef struct {u32 reserved[131072],planned[131072];} thermal_scratch;
extern int thermal_capture_image(volatile u32 *,const u32 *,const u16 *,u32,thermal_record *,u32,u32);
extern int thermal_restore_image(volatile u32 *,const u32 *,const thermal_record *,u32,thermal_scratch *,u32);
#define MAX_RECORDS 131072u
#define MAX_PALETTE 1048576u
#define MAX_PAYLOAD 8388608u
#define MAX_APPENDIX (36u+MAX_PALETTE+MAX_RECORDS*24u)
#define INDEX_BYTES 262144u
#define MAX_CONFIG 33554432u
#define STAGES 16u
typedef struct {u32 image,kind,size;u8 *bytes;} stage;
typedef struct {volatile u32 lock;u8 *catalog;u32 length;stage images[STAGES];} registry;
typedef void *(__attribute__((cdecl)) *alloc_fn)(u32);
typedef void (__attribute__((cdecl)) *free_fn)(void *);
typedef u32 (__attribute__((thiscall)) *grow_fn)(void *,u32,u32);
static u32 word(u32 p,u32 off){return *(const u32 *)(p+off);}
static void *allocate(u32 base,u32 n){return ((alloc_fn)word(base,0xb074f0))(n);}
static void release(u32 base,void *p){if(p)((free_fn)word(base,0xb074f4))(p);}
static registry *reg(volatile u32 *s){return (registry *)((u32)s+0x984020u);}
static void lock(registry *r){while(__atomic_exchange_n(&r->lock,1,__ATOMIC_ACQUIRE)) __asm__ volatile("pause");}
static void unlock(registry *r){__atomic_store_n(&r->lock,0,__ATOMIC_RELEASE);}
static void copy(u8 *to,const u8 *from,u32 n){u32 i;for(i=0;i<n;++i)to[i]=from[i];}
static int same(const u8 *a,const u8 *b,u32 n){u32 i;for(i=0;i<n;++i)if(a[i]!=b[i])return 0;return 1;}
static u32 g16(const u8 *p){return (u32)p[0]|((u32)p[1]<<8);}
static u32 g32(const u8 *p){return g16(p)|(g16(p+2)<<16);}
static void p16(u8 *p,u32 n){volatile u8 *q=p;q[0]=(u8)n;q[1]=(u8)(n>>8);}
static void p32(u8 *p,u32 n){p16(p,n);p16(p+2,n>>16);}
static u32 crc(const u8 *p,u32 n){
    u32 table[256],i,k,v,x=0xffffffffu;
    for(i=0;i<256;++i){v=i;for(k=0;k<8;++k)v=(v>>1)^(0xedb88320u&-(v&1u));table[i]=v;}
    for(i=0;i<n;++i)x=(x>>8)^table[(x^p[i])&255u];
    return ~x;
}
static int ordered_names(const u8 *a,const u8 *b){
    u32 i,n=a[0]<b[0]?a[0]:b[0];
    for(i=1;i<=n;++i)if(a[i]!=b[i])return a[i]<b[i];
    return a[0]<b[0];
}
/* Layout: 65536 DWORD offsets, then sorted [u16 runtime id, u16 length,
 * SCTHERM2 signature]. Configuration is copied, owned by the process and
 * atomically replaced. Only the owner VM supplies it. */
static int valid_catalog(const u8 *b,u32 n){
    u32 pos=INDEX_BYTES,id,len,seen=0,i;
    const u8 *last=0;
    if(!b||n<=INDEX_BYTES||n>MAX_CONFIG||g32(b))return 0;
    while(pos<n){
        if(n-pos<4)return 0;
        id=g16(b+pos);len=g16(b+pos+2);
        if(!id||len<30||len>512||len>n-pos-4||g32(b+id*4)!=pos)return 0;
        if(!b[pos+4]||b[pos+4]>128||b[pos+4]+29u>len)return 0;
        if(last&&!ordered_names(last,b+pos+4))return 0;
        last=b+pos+4;pos+=4+len;++seen;
    }
    for(i=1;i<65536u;++i)if(g32(b+i*4)){
        u32 at=g32(b+i*4);
        if(at<INDEX_BYTES||at>n-4||g16(b+at)!=i||!seen)return 0;
        --seen;
    }
    return pos==n&&!seen;
}
int fusion_persistence_config(u32 base,volatile u32 *s,const u8 *b,u32 n){
    registry *r=reg(s);u8 *fresh=0,*old;
    if(n){
        if(!valid_catalog(b,n))return 0;
        fresh=allocate(base,n);if(!fresh)return 0;
        copy(fresh,b,n);
    }
    lock(r);old=r->catalog;r->catalog=fresh;r->length=n;unlock(r);
    release(base,old);return 1;
}
static const u8 *signature(registry *r,u32 id,u32 *len){
    u32 off;if(!r->catalog||!id||id>65535)return 0;
    off=g32(r->catalog+id*4);
    if(off<INDEX_BYTES||off>r->length-4)return 0;
    *len=g16(r->catalog+off+2);
    if(*len>r->length-off-4||*len<30)return 0;
    return r->catalog+off+4;
}
static int carrier(const u8 *sig,u32 len,u32 klass){
    u32 sem;
    if(!sig||!sig[0]||sig[0]+1u>=len)return 0;
    sem=sig[1+sig[0]];
    return (klass==1&&(sem==2||sem==3||sem==6))||(klass==2&&sem==4);
}
static int put(registry *r,u32 image,u32 kind,u8 *bytes,u32 size){
    u32 i,free_slot=STAGES;
    for(i=0;i<STAGES;++i){
        if(r->images[i].image==image)return 0;
        if(!r->images[i].image&&free_slot==STAGES)free_slot=i;
    }
    if(free_slot==STAGES)return 0;
    r->images[free_slot].kind=kind;r->images[free_slot].size=size;
    r->images[free_slot].bytes=bytes;r->images[free_slot].image=image;
    return 1;
}
static u8 *take(registry *r,u32 image,u32 kind,u32 *size){
    u32 i;u8 *b=0;
    lock(r);
    for(i=0;i<STAGES;++i)if(r->images[i].image==image&&(!kind||r->images[i].kind==kind)){
        b=r->images[i].bytes;*size=r->images[i].size;
        r->images[i].image=0;r->images[i].bytes=0;break;
    }
    unlock(r);return b;
}
void thermal_persist_drop(u32 base,volatile u32 *s,u32 image){
    u32 size=0;release(base,take(reg(s),image,0,&size));
}
static int origin(u32 base,const u32 *cells,const thermal_record *r,u32 *x,u32 *y){
    u32 p=cells[r->index],klass=(r->material_class_direction>>16)&255u;
    if(!p)return 0;
    if(klass==1&&word(p,0)==base+0xc0bb90u){*x=word(p,0x18);*y=word(p,0x1c);}
    else if(klass==2&&word(p,0)==base+0xc07bccu){*x=word(p,0x20);*y=word(p,0x24);}
    else return 0;
    *x-=r->index&511u;*y-=r->index>>9;
    return !((*x|*y)&511u);
}
/* Called at 74045A after all serialization rows and before destruction,
 * only from the verified detached-block consumer. */
void thermal_persist_capture(u32 base,volatile u32 *s,u32 image,u32 block){
    registry *r=reg(s);thermal_record *records=0;u16 *map=0;
    u8 *out=0,*dst;const u32 *cells;const u8 *sig;
    u32 n,i,id,len=0,klass,ml=2,used=0,pos,bytes,x=0,y=0,xx,yy;
    int got;
    if(!image||!block||!s[17]||s[0x984008/4]||!s[0x984000/4])return;
    if(word(image,0x54)!=512||word(image,0x58)!=512||
       word(image,0x5c)!=262144||word(image,0x70)<262144||!word(image,0x6c)||!word(block,0))return;
    cells=(const u32 *)word(block,0);
    lock(r);
    if(!r->catalog)goto done;
    records=allocate(base,MAX_RECORDS*sizeof(*records));map=allocate(base,65536u*2u);
    if(!records||!map)goto done;
    got=thermal_capture_image(s,cells,(const u16 *)word(image,0x6c),512,records,MAX_RECORDS,base);
    if(got<=0)goto done;
    n=(u32)got;
    for(i=0;i<65536u;++i)map[i]=0;
    for(i=0;i<n;++i){
        id=records[i].material_class_direction&65535u;
        klass=(records[i].material_class_direction>>16)&255u;
        sig=signature(r,id,&len);
        if(!carrier(sig,len,klass)||!origin(base,cells,records+i,&xx,&yy))goto done;
        if(!i){x=xx;y=yy;}else if(xx!=x||yy!=y)goto done;
        if(!map[id]){map[id]=1;ml+=2+len;if(ml>MAX_PALETTE)goto done;}
    }
    bytes=36+ml+n*24u;out=allocate(base,bytes);if(!out)goto done;
    p32(out,0x48544353u);p32(out+4,0x324d5245u);
    p32(out+8,0);p32(out+12,0);p32(out+16,x);p32(out+20,y);
    p32(out+24,ml);p32(out+28,n);dst=out+34;
    for(pos=INDEX_BYTES;pos<r->length;pos+=4+len){
        id=g16(r->catalog+pos);len=g16(r->catalog+pos+2);
        if(!map[id])continue;
        map[id]=(u16)++used;p16(dst,len);copy(dst+2,r->catalog+pos+4,len);dst+=2+len;
    }
    if(!used||used>65535u||dst!=out+32+ml)goto done;
    p16(out+32,used);
    for(i=0;i<n;++i){
        thermal_record *v=records+i;
        p32(dst,v->index);p32(dst+4,(v->material_class_direction&0xffff0000u)|map[v->material_class_direction&65535u]);
        p32(dst+8,v->t_lo);p32(dst+12,v->t_hi);p32(dst+16,v->l_lo);p32(dst+20,v->l_hi);dst+=24;
    }
    if(put(r,image,1,out,bytes))out=0;
done:
    release(base,out);release(base,map);release(base,records);unlock(r);
}
/* After native serializer, before compression; native string reserve owns its
 * allocator and original contents. No registry lock during that game call. */
void thermal_persist_append(u32 base,volatile u32 *s,u32 image,u32 str){
    u32 size=0,n,cap,total;u8 *b=take(reg(s),image,1,&size),*p;
    if(!b)return;
    n=word(str,0x10);cap=word(str,0x14);
    if(!n||n>cap||n>MAX_PAYLOAD||size>MAX_PAYLOAD-n)goto done;
    total=n+size;p=(u8 *)(cap<16?str:word(str,0));
    if(!p)goto done;
    p32(b+8,n);p32(b+12,crc(p,n));p32(b+size-4,crc(b,size-4));
    if(!((grow_fn)(base+0x1df30))((void *)str,total,0))goto done;
    if(word(str,0x10)!=n||word(str,0x14)<total)goto done;
    p=(u8 *)(word(str,0x14)<16?str:word(str,0));
    copy(p+n,b,size);p[total]=0;*(u32 *)(str+0x10)=total;
done:release(base,b);
}
/* Native reader finished the original prefix. Use logical string length,
 * not the native reader's capacity-derived bound; never change its cursor. */
void thermal_persist_read(u32 base,volatile u32 *s,u32 image,u32 reader){
    registry *r=reg(s);u32 n=word(reader,0x14),cap=word(reader,0x18),prefix=word(reader,0x1c),size,ml,count;
    const u8 *p,*a;u8 *b;
    if(!image||*(const u8 *)(reader+0x24)||!prefix||prefix>n||n>cap||n>MAX_PAYLOAD)return;
    if(n==prefix)return;
    size=n-prefix;if(size<38||size>MAX_APPENDIX)return;
    p=(const u8 *)(cap<16?reader+4:word(reader,4));if(!p)return;
    a=p+prefix;
    if(g32(a)!=0x48544353u||g32(a+4)!=0x324d5245u||g32(a+8)!=prefix)return;
    ml=g32(a+24);count=g32(a+28);
    if(ml<2||ml>MAX_PALETTE||!count||count>MAX_RECORDS||size!=36+ml+count*24u)return;
    if(g32(a+12)!=crc(p,prefix)||g32(a+size-4)!=crc(a,size-4))return;
    lock(r);
    if(r->catalog){
        b=allocate(base,size);
        if(b){copy(b,a,size);if(!put(r,image,2,b,size))release(base,b);}
    }
    unlock(r);
}
/* Last setter completed. The original descriptor has not published its
 * ready mark. Every new cell is checked against its exact saved material
 * signature, carrier, coordinate and native identity. */
void thermal_persist_restore(u32 base,volatile u32 *s,u32 image,u32 desc){
    registry *r=reg(s);u32 size=0,*offsets=0,ml,n,pc,pos,i,len=0,ord,id,klass,xx,yy,block;
    u8 *b=take(r,image,2,&size);const u8 *sig,*last=0,*p;
    const u32 *cells;thermal_record *records=0;thermal_scratch *scratch=0;
    if(!b)return;
    if(!desc||word(desc,0xc8)||s[0x984008/4]||word(desc,0x20)!=g32(b+16)||
       word(desc,0x24)!=g32(b+20)||!(block=word(desc,0x30))||!word(block,0))goto cleanup;
    cells=(const u32 *)word(block,0);ml=g32(b+24);n=g32(b+28);
    if(size!=36+ml+n*24u)goto cleanup;
    pc=g16(b+32);if(!pc||pc>n)goto cleanup;
    offsets=allocate(base,(pc+1)*4u);records=allocate(base,n*sizeof(*records));scratch=allocate(base,sizeof(*scratch));
    if(!offsets||!records||!scratch)goto cleanup;
    pos=34;
    for(i=1;i<=pc;++i){
        if(pos+2>32+ml)goto cleanup;
        len=g16(b+pos);pos+=2;
        if(len<30||len>512||len>32+ml-pos||!b[pos]||b[pos]+29u>len)goto cleanup;
        if(last&&!ordered_names(last,b+pos))goto cleanup;
        last=b+pos;offsets[i]=pos;pos+=len;
    }
    if(pos!=32+ml)goto cleanup;
    lock(r);if(!r->catalog)goto unlock_done;
    for(i=0;i<n;++i){
        thermal_record *v=records+i;u32 cell,off,material;
        p=b+32+ml+i*24;
        v->index=g32(p);v->material_class_direction=g32(p+4);
        v->t_lo=g32(p+8);v->t_hi=g32(p+12);v->l_lo=g32(p+16);v->l_hi=g32(p+20);
        ord=v->material_class_direction&65535u;klass=(v->material_class_direction>>16)&255u;
        if(!ord||ord>pc||v->index>=262144u||(i&&v->index<=records[i-1].index)||
           !origin(base,cells,v,&xx,&yy)||xx!=g32(b+16)||yy!=g32(b+20))goto unlock_done;
        cell=cells[v->index];material=word(cell,0x14);if(!material)goto unlock_done;id=word(material,0x30);sig=signature(r,id,&len);
        off=offsets[ord]&0x7fffffffu;
        if(!carrier(sig,len,klass)||len!=g16(b+off-2)||!same(sig,b+off,len))goto unlock_done;
        offsets[ord]|=0x80000000u;
        v->material_class_direction=(v->material_class_direction&0xffff0000u)|id;
    }
    for(i=1;i<=pc;++i)if(!(offsets[i]&0x80000000u))goto unlock_done;
    (void)thermal_restore_image(s,cells,records,n,scratch,base);
unlock_done:unlock(r);
cleanup:release(base,scratch);release(base,records);release(base,offsets);release(base,b);
}
