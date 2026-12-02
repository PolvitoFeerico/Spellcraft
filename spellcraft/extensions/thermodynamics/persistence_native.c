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
extern int thermal_restore_cells(volatile u32 *,const u32 *,u32,const thermal_record *,u32,thermal_scratch *,u32);
#define MAX_RECORDS 131072u
#define MAX_PALETTE 1048576u
#define MAX_PAYLOAD 8388608u
#define MAX_APPENDIX (36u+MAX_PALETTE+MAX_RECORDS*24u)
#define INDEX_BYTES 262144u
#define MAX_CONFIG 33554432u
#define STAGES 32u /* bounded shared ordinary/solid stages */
typedef struct {u32 image,kind,size;u8 *bytes;u32 capacity;} stage;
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
    registry *r=reg(s);u8 *fresh=0,*old;u32 i;
    if(n){
        if(!valid_catalog(b,n))return 0;
        fresh=allocate(base,n);if(!fresh)return 0;
        copy(fresh,b,n);
    }
    lock(r);old=r->catalog;r->catalog=fresh;r->length=n;
    /* No cross-session frame, image or descriptor staging. */
    for(i=0;i<STAGES;++i)if(r->images[i].image){
        release(base,r->images[i].bytes);r->images[i].image=0;r->images[i].bytes=0;
    }
    unlock(r);
    release(base,old);return 1;
}
/* V43: cancellation/reset share the real dispatch gate, not a Lua
 * check-then-act. Reset is only for a confirmed session boundary. Never
 * release quarantine or clear a live/uncertain conversion. Lock order:
 * gate -> persistence registry -> thermal side lock (try-lock).
 * Registry and records are retired together on an admitted reset.
 */
int fusion_session_control(u32 base,volatile u32 *s,u32 reset){
    volatile u32 *p=s+0x984000u/4;
    registry *r=reg(s);
    u32 expected=0,i;
    int result=0,registry_held=0;
    if(reset>1||p[2])return 0;
    if(!__atomic_compare_exchange_n(p+1,&expected,1,0,__ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE))return 0;
    if(reset){
        expected=0;
        if(!__atomic_compare_exchange_n(&r->lock,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED))goto done;
        registry_held=1;
    }
    expected=0;
    if(!__atomic_compare_exchange_n(s+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED))goto done;
    if(!p[2]&&!p[4]&&s[18]!=14 &&
        (reset || !(s[18]==1&&s[19]==9&&s[0x458/4]==6))){
        /* Exact V27 resettable range; never erase code, lock or process
         * domain/gate. Increment ticket epoch before retiring ownership. */
        s[18]=0;s[38]=0;++s[29];
        s[0x458/4]=0;s[0x468/4]=0;s[26]=0;
        if(reset){
            s[17]=0;
            for(i=1024;i<0x984000u/4;++i)s[i]=0;
        }
        result=1;
    }
    __atomic_store_n(s+16,0,__ATOMIC_RELEASE);
    if(result&&reset){
        release(base,r->catalog);r->catalog=0;r->length=0;
        for(i=0;i<STAGES;++i){
            if(r->images[i].image)release(base,r->images[i].bytes);
            r->images[i].image=0;r->images[i].bytes=0;
        }
    }
done:
    if(registry_held)unlock(r);
    if(p[2]||p[4]){
        __atomic_store_n(p+1,2,__ATOMIC_RELEASE);
        return 0;
    }
    __atomic_store_n(p+1,0,__ATOMIC_RELEASE);
    return result;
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
    return (klass==1&&(sem==2||sem==3||sem==6))||(klass==2&&sem==4)||(klass==3&&sem==1);
}
static int put(registry *r,u32 image,u32 kind,u8 *bytes,u32 size){
    u32 i,free_slot=STAGES;
    for(i=0;i<STAGES;++i){
        if(r->images[i].image==image&&r->images[i].kind==kind)return 0;
        if(!r->images[i].image&&free_slot==STAGES)free_slot=i;
    }
    if(free_slot==STAGES)return 0;
    r->images[free_slot].kind=kind;r->images[free_slot].size=size;
    r->images[free_slot].bytes=bytes;r->images[free_slot].capacity=size;r->images[free_slot].image=image;
    return 1;
}
static u8 *take(registry *r,u32 image,u32 kind,u32 *size){
    u32 i;u8 *b=0;
    lock(r);
    for(i=0;i<STAGES;++i)if(r->images[i].image==image&&(!kind||r->images[i].kind==kind)){
        b=r->images[i].bytes;*size=r->images[i].size;
        r->images[i].image=0;r->images[i].bytes=0;r->images[i].capacity=0;break;
    }
    unlock(r);return b;
}
void thermal_persist_drop(u32 base,volatile u32 *s,u32 image){
    u32 size=0;u8 *b;
    while((b=take(reg(s),image,0,&size))!=0)release(base,b);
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

/* V42: independent solid section in the SAME decompressed native image.
 * Frame -> temporary image -> loaded descriptor. Stable native body key
 * and local matrix index, not a world coordinate or saved pointer.
 * Header: magic, prefix length/CRC, section bytes, body count.
 * Body: bytes, key lo/hi, dimensions, matrix CRC, signature length, count;
 * signature followed by index, direction, temperature and latent bits.
 */
#define SOLID_MAX 4194304u
#define SOLID_AREA (SOLID_MAX/4u)
#define SOLID_HEADER 24u
#define SOLID_BODY 32u
static int solid_matrix(u32 rec,u32 *w,u32 *h,u32 *n,const u32 **words){
    *w=word(rec,0x50);*h=word(rec,0x54);
    if(!*w||!*h||*w>SOLID_AREA/ *h)return 0;
    *n=*w* *h;
    *words=(const u32 *)word(rec,0x68);
    return *words && word(rec,0x58)==*n && word(rec,0x6c)>=*n;
}
static int solid_key(u32 rec,u32 body){
    u32 lo=word(rec,0),hi=word(rec,4);
    return (lo|hi) && !(lo==0xffffffffu&&hi==0xffffffffu) &&
        lo==word(body,0x110)&&hi==word(body,0x114);
}
static u32 solid_material(u32 base,u32 body){
    u32 assoc=word(body,0x11c),mat;
    if(!assoc||word(assoc,0)!=body)return 0;
    mat=word(assoc,0x38);
    if(!mat||word(mat,0x38)!=3||!word(mat,0x30)||word(mat,0x30)>65535)return 0;
    (void)base;return mat;
}
static int solid_cell(u32 base,u32 body,u32 mat,u32 cell,u32 x,u32 y){
    return cell && !(cell&3) && word(cell,0)==base+0xbf8a6cu &&
        word(cell,0x18)==body && word(cell,0x14)==mat &&
        word(cell,0x38)==word(body,0x110) && word(cell,0x3c)==word(body,0x114) &&
        word(cell,0x30)==x && word(cell,0x34)==y;
}
static int solid_section(const u8 *b,u32 n){
    u32 pos=SOLID_HEADER,items,i,w,h,len,count,size,previous,k;
    if(!b||n<SOLID_HEADER+SOLID_BODY+4||n>SOLID_MAX||
       g32(b)!=0x4f534353u||g32(b+4)!=0x3144494cu||g32(b+16)!=n)return 0;
    items=g32(b+20);if(!items||items>(n-SOLID_HEADER-4)/SOLID_BODY)return 0;
    for(i=0;i<items;++i){
        if(n-4-pos<SOLID_BODY)return 0;
        size=g32(b+pos);w=g32(b+pos+12);h=g32(b+pos+16);
        len=g32(b+pos+24);count=g32(b+pos+28);
        if(!(g32(b+pos+4)|g32(b+pos+8))||!w||!h||w>SOLID_AREA/h||
            len<30||len>512||!count||count>MAX_RECORDS||count>w*h||
            size!=SOLID_BODY+len+24u*count||size>n-4-pos)return 0;
        previous=0;
        for(k=0;k<count;++k){
            const u8 *v=b+pos+SOLID_BODY+len+24*k;
            u32 idx=g32(v),dir=g32(v+4);
            if(idx>=w*h||(k&&idx<=previous)||dir>2)return 0;
            previous=idx;
        }
        pos+=size;
    }
    return pos==n-4;
}
/* Extract one body while the original native matrix of cell pointers lives.
 * The native serialized attribute matrix was constructed from those pointers.
 * Reject ambiguous geometry or materials, never infer energy from attributes. */
void thermal_solid_save(u32 base,volatile u32 *s,u32 frame,u32 body,u32 rec,u32 matrix){
    registry *r=reg(s);
    const u32 *words,*cells;const u8 *sig;
    u32 w,h,area,mat,id,sl=0,i,k,count=0,occupied=0,assoc,begin,end,size,oldsize=0,total;
    u32 expected=0,capacity;u8 *part=0,*fresh=0,*old=0,*dst;int held=0;
    if(!frame||!body||!rec||!matrix||!s[17]||s[0x984008/4]||!s[0x984000/4]||
        !solid_key(rec,body)||!solid_matrix(rec,&w,&h,&area,&words))return;
    if(word(matrix,0)!=w||word(matrix,4)!=h||word(matrix,8)!=area||
        word(matrix,0x1c)<area||!word(matrix,0x18))return;
    cells=(const u32 *)word(matrix,0x18);
    mat=solid_material(base,body);if(!mat)return;
    id=word(mat,0x30);
    if(word(rec,8)!=word(mat,0x34))return;
    assoc=word(body,0x11c);begin=word(assoc,4);end=word(assoc,8);
    if(!begin||end<begin||((end-begin)&3)||word(assoc,0xc)<end)return;
    lock(r);
    sig=signature(r,id,&sl);if(!carrier(sig,sl,3))goto finish;
    /* Maximum output is budgeted by actual body area, not a fixed dimension. */
    k=area<MAX_RECORDS?area:MAX_RECORDS;
    part=allocate(base,SOLID_BODY+sl+k*24u);if(!part)goto finish;
    if(!__atomic_compare_exchange_n(s+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED))goto finish;
    held=1;dst=part+SOLID_BODY+sl;
    for(i=0;i<area;++i){
        u32 cell=cells[i],hash,j,dir;volatile u32 *entry,*found=0;
        if(!cell){if(words[i])goto finish;continue;}
        if(!words[i]||!solid_cell(base,body,mat,cell,i%w,i/w))goto finish;
        ++occupied;
        hash=((cell>>2)*0x9e3779b1u)>>18;entry=s+1024+hash*32;
        for(j=0;j<8;++j,entry+=4)if(entry[0]==cell){if(found)goto finish;found=entry;}
        if(!found)continue;
        dir=found[1];if(dir==0xffffffffu)dir=2;else if(dir>1)goto finish;
        if(count>=k)goto finish;
        p32(dst,i);p32(dst+4,dir);p32(dst+8,found[2]);p32(dst+12,found[3]);
        p32(dst+16,dir?found[0x303000u/4]:0);p32(dst+20,dir?found[0x303000u/4+1]:0);
        ++count;dst+=24;
    }
    if(occupied!=(end-begin)/4u)goto finish;
    /* Association must refer to the exact native matrix cells. */
    for(i=begin;i<end;i+=4){
        u32 cell=word(i,0),x,y;
        if(!cell||word(cell,0)!=base+0xbf8a6cu)goto finish;
        x=word(cell,0x30);y=word(cell,0x34);
        if(x>=w||y>=h||cells[y*w+x]!=cell)goto finish;
    }
    __atomic_store_n(s+16,0,__ATOMIC_RELEASE);held=0;
    if(!count)goto finish;
    size=SOLID_BODY+sl+count*24u;
    p32(part,size);p32(part+4,word(rec,0));p32(part+8,word(rec,4));
    p32(part+12,w);p32(part+16,h);p32(part+20,crc((const u8 *)words,area*4u));
    p32(part+24,sl);p32(part+28,count);copy(part+SOLID_BODY,sig,sl);
    /* Append within a per-call frame stage, with a hard total byte budget. */
    for(i=0;i<STAGES;++i)if(r->images[i].image==frame&&r->images[i].kind==3)break;
    if(i<STAGES){old=r->images[i].bytes;oldsize=r->images[i].size;}
    if(oldsize){
        u32 pos=SOLID_HEADER;
        while(pos<oldsize-4){
            if(g32(old+pos+4)==word(rec,0)&&g32(old+pos+8)==word(rec,4))goto finish;
            pos+=g32(old+pos);
        }
    }
    total=(oldsize?oldsize:SOLID_HEADER+4)+size;
    if(total>SOLID_MAX)goto finish;
    /* Geometric growth avoids copying every previously serialized body on
     * every append. Only logical bytes are written; no slack reaches disk. */
    if(oldsize && r->images[i].capacity>=total){
        p32(old+16,total);p32(old+20,g32(old+20)+1);
        copy(old+oldsize-4,part,size);p32(old+total-4,0);
        r->images[i].size=total;goto finish;
    }
    capacity=oldsize?r->images[i].capacity:total;
    if(capacity<4096u)capacity=4096u;
    while(capacity<total)capacity=capacity>SOLID_MAX/2u?SOLID_MAX:capacity*2u;
    fresh=allocate(base,capacity);if(!fresh)goto finish;
    if(oldsize)copy(fresh,old,oldsize-4);
    else {p32(fresh,0x4f534353u);p32(fresh+4,0x3144494cu);p32(fresh+8,0);p32(fresh+12,0);p32(fresh+20,0);}
    p32(fresh+16,total);p32(fresh+20,g32(fresh+20)+1);
    copy(fresh+(oldsize?oldsize-4:SOLID_HEADER),part,size);p32(fresh+total-4,0);
    if(oldsize){r->images[i].bytes=fresh;r->images[i].size=total;r->images[i].capacity=capacity;release(base,old);fresh=0;}
    else if(put(r,frame,3,fresh,total)){
        for(i=0;i<STAGES;++i)if(r->images[i].image==frame&&r->images[i].kind==3){r->images[i].capacity=capacity;break;}
        fresh=0;
    }
finish:
    if(held)__atomic_store_n(s+16,0,__ATOMIC_RELEASE);
    release(base,fresh);release(base,part);unlock(r);
}
void thermal_solid_frame_drop(u32 base,volatile u32 *s,u32 frame){
    u32 n=0;release(base,take(reg(s),frame,3,&n));
}
/* Exact caller transfers frame-owned bytes to the temporary image. */
void thermal_solid_to_image(u32 base,volatile u32 *s,u32 frame,u32 image){
    registry *r=reg(s);u32 n=0;u8 *b=take(r,frame,3,&n);
    if(!b)return;
    lock(r);if(!image||!r->catalog||!put(r,image,4,b,n))release(base,b);unlock(r);
}
static void solid_to_descriptor(u32 base,volatile u32 *s,u32 image,u32 desc){
    registry *r=reg(s);u32 n=0;u8 *b=take(r,image,5,&n);
    if(!b)return;
    lock(r);
    if(!desc||word(desc,0xc8)||!word(desc,0xa4)||word(desc,0xa8)<=word(desc,0xa4)||
        !r->catalog||!put(r,desc,6,b,n))release(base,b);
    unlock(r);
}
void thermal_solid_descriptor_drop(u32 base,volatile u32 *s,u32 desc){
    u32 n=0;release(base,take(reg(s),desc,6,&n));
}
/* Called only on successful new-body creation, after native transforms and
 * before completion of descriptor integration. A body is restored once. */
void thermal_solid_load(u32 base,volatile u32 *s,u32 desc,u32 body,u32 rec){
    registry *r=reg(s);u8 *b=0,*part=0;
    const u32 *words;const u8 *sig;u32 w,h,area,n,sl=0,pos,i,j,mat,id,assoc,begin,end,occupied=0;
    u32 *cells=0,record_begin,record_end,match=0;
    thermal_record *records=0;thermal_scratch *scratch=0;
    if(!desc||!body||!rec||s[0x984008/4]||!s[0x984000/4])return;
    /* Ordinary new-world bodies have no thermal appendix. Check the
     * owned registry before touching any body, record or descriptor fields.
     * Hold its lock through validation so a stage cannot be retired midway. */
    lock(r);
    if(!r->catalog){unlock(r);return;}
    for(i=0;i<STAGES;++i)if(r->images[i].image==desc&&r->images[i].kind==6){
        b=r->images[i].bytes;n=r->images[i].size;break;
    }
    if(!b){unlock(r);return;}
    if(word(rec,0x4c)!=24||!solid_key(rec,body)||!solid_matrix(rec,&w,&h,&area,&words))goto finish;
    record_begin=word(desc,0xa4);record_end=word(desc,0xa8);
    if(!record_begin||record_end<record_begin||record_end-record_begin>0x1000000u||
        (record_end-record_begin)%0x70||rec<record_begin||rec>=record_end||(rec-record_begin)%0x70)goto finish;
    for(i=record_begin;i<record_end;i+=0x70)
        if(word(i,0)==word(rec,0)&&word(i,4)==word(rec,4))++match;
    if(match!=1)goto finish;
    mat=solid_material(base,body);if(!mat)goto finish;
    id=word(mat,0x30);
    if(word(rec,8)!=id)goto finish;
    for(pos=SOLID_HEADER;pos<n-4;pos+=g32(b+pos)){
        if(g32(b+pos+4)==word(rec,0)&&g32(b+pos+8)==word(rec,4)){
            if(part)goto finish;
            part=b+pos;
        }
    }
    if(!part||!(n=g32(part+28)))goto finish;
    /* Consume once even if rejected: no replay of thermal state on another body. */
    p32(part+28,0);
    sig=signature(r,id,&sl);
    if(!carrier(sig,sl,3)||sl!=g32(part+24)||!same(sig,part+SOLID_BODY,sl)||
        w!=g32(part+12)||h!=g32(part+16)||crc((const u8 *)words,area*4u)!=g32(part+20))goto finish;
    assoc=word(body,0x11c);begin=word(assoc,4);end=word(assoc,8);
    if(!begin||end<=begin||((end-begin)&3)||word(assoc,0xc)<end||(end-begin)/4u>area)goto finish;
    cells=allocate(base,area*4u);records=allocate(base,n*sizeof(*records));scratch=allocate(base,sizeof(*scratch));
    if(!cells||!records||!scratch)goto finish;
    for(i=0;i<area;++i)cells[i]=0;
    for(i=begin;i<end;i+=4){
        u32 cell=word(i,0),x,y,k;
        if(!cell||word(cell,0)!=base+0xbf8a6cu)goto finish;
        x=word(cell,0x30);y=word(cell,0x34);
        if(x>=w||y>=h||!solid_cell(base,body,mat,cell,x,y))goto finish;
        k=y*w+x;if(!words[k]||cells[k])goto finish;
        cells[k]=cell;++occupied;
    }
    for(i=0,j=0;i<area;++i)if(words[i]){if(!cells[i])goto finish;++j;}
    if(j!=occupied)goto finish;
    for(i=0;i<n;++i){
        const u8 *v=part+SOLID_BODY+sl+i*24u;
        thermal_record *t=records+i;
        t->index=g32(v);if(t->index>=area||!cells[t->index])goto finish;
        t->material_class_direction=id|(3u<<16)|(g32(v+4)<<24);
        t->t_lo=g32(v+8);t->t_hi=g32(v+12);t->l_lo=g32(v+16);t->l_hi=g32(v+20);
    }
    (void)thermal_restore_cells(s,cells,area,records,n,scratch,base);
finish:
    release(base,scratch);release(base,records);release(base,cells);unlock(r);
}

/* After native serializer, before compression; native string reserve owns its
 * allocator and original contents. No registry lock during that game call. */
void thermal_persist_append(u32 base,volatile u32 *s,u32 image,u32 str){
    u32 size=0,ss=0,n,cap,total,checksum;
    u8 *b=take(reg(s),image,1,&size),*solid=take(reg(s),image,4,&ss),*p;
    if(!b&&!solid)return;
    n=word(str,0x10);cap=word(str,0x14);
    if(!n||n>cap||n>MAX_PAYLOAD||size>MAX_PAYLOAD-n||ss>MAX_PAYLOAD-n-size)goto done;
    total=n+size+ss;p=(u8 *)(cap<16?str:word(str,0));if(!p)goto done;
    checksum=crc(p,n);
    if(b){p32(b+8,n);p32(b+12,checksum);p32(b+size-4,crc(b,size-4));}
    if(solid){p32(solid+8,n);p32(solid+12,checksum);p32(solid+ss-4,crc(solid,ss-4));}
    if(!((grow_fn)(base+0x1df30))((void *)str,total,0))goto done;
    if(word(str,0x10)!=n||word(str,0x14)<total)goto done;
    p=(u8 *)(word(str,0x14)<16?str:word(str,0));
    if(b)copy(p+n,b,size);
    if(solid)copy(p+n+size,solid,ss);
    p[total]=0;*(u32 *)(str+0x10)=total;
done:release(base,solid);release(base,b);
}
/* Native reader finished the original prefix. Use logical string length,
 * not the native reader's capacity-derived bound; never change its cursor. */
void thermal_persist_read(u32 base,volatile u32 *s,u32 image,u32 reader){
    registry *r=reg(s);u32 n=word(reader,0x14),cap=word(reader,0x18),prefix=word(reader,0x1c),size,ml,count;
    u32 offset,bytes,kind,seen=0,checksum;
    const u8 *p,*a;u8 *b;
    if(!image||*(const u8 *)(reader+0x24)||!prefix||prefix>=n||n>cap||n>MAX_PAYLOAD)return;
    p=(const u8 *)(cap<16?reader+4:word(reader,4));if(!p)return;
    checksum=crc(p,prefix);
    /* Validate every section before publishing either stage. */
    for(offset=prefix;offset<n;offset+=bytes){
        size=n-offset;a=p+offset;
        if(size<28||g32(a+8)!=prefix||g32(a+12)!=checksum)return;
        if(g32(a)==0x48544353u&&g32(a+4)==0x324d5245u){
            if(size<38||seen&1u)return;
            ml=g32(a+24);count=g32(a+28);
            if(ml<2||ml>MAX_PALETTE||!count||count>MAX_RECORDS)return;
            bytes=36+ml+count*24u;if(bytes>size||bytes>MAX_APPENDIX)return;
            seen|=1u;
        }else if(g32(a)==0x4f534353u&&g32(a+4)==0x3144494cu){
            if(seen&2u)return;
            bytes=g32(a+16);if(bytes>size||!solid_section(a,bytes))return;
            seen|=2u;
        }else return;
        if(g32(a+bytes-4)!=crc(a,bytes-4))return;
    }
    lock(r);
    if(r->catalog)for(offset=prefix;offset<n;offset+=bytes){
        a=p+offset;
        if(g32(a)==0x48544353u){bytes=36+g32(a+24)+g32(a+28)*24u;kind=2;}
        else {bytes=g32(a+16);kind=5;}
        b=allocate(base,bytes);if(b){copy(b,a,bytes);if(!put(r,image,kind,b,bytes))release(base,b);}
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
    solid_to_descriptor(base,s,image,desc);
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
