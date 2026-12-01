/* EXT-003 V40: one immutable native chunk image, before destruction.
 * No calls into Lua or game functions. Caller owns the grid, image and output.
 * The row helper remains available for the historical adapter; the whole-image
 * entry holds the thermal lock once, avoiding mixed thermal snapshots.
 */
typedef unsigned int u32;
typedef unsigned short u16;
typedef struct { u32 index, material_class_direction, t_lo, t_hi, l_lo, l_hi; } thermal_record;
#define MAX_RECORDS 131072u
static int capture_span(volatile u32 *storage,const u32 *cells,const u16 *words,
                        u32 first,u32 count,thermal_record *output,u32 capacity,
                        u32 module_base,u32 *n)
{
    u32 i;
    for(i=0;i<count;++i) {
        u32 p=cells[i],hash,k,klass,id,dir,encoded;
        const u32 *cell,*material;
        volatile u32 *entry,*found=0;
        thermal_record *r;
        if(!p) continue;
        hash=((p>>2)*0x9e3779b1u)>>18;
        entry=storage+1024+hash*32;
        for(k=0;k<8;++k,entry+=4) if(entry[0]==p) {
            if(found) return 0;
            found=entry;
        }
        if(!found) continue;
        cell=(const u32 *)p;
        if(cell[0]==module_base+0xc0bb90u) klass=1;
        else if(cell[0]==module_base+0xc07bccu) klass=2;
        else if(cell[0]==module_base+0xbf8a6cu || cell[0]==module_base+0xc096e0u)
            continue; /* Solid body serialization and combustion are separate. */
        else return 0;
        material=(const u32 *)cell[5];
        if(!material || material[14]!=klass) return 0;
        id=material[12];
        if(!id || id>65535 || !(words[i]&0x7fffu) ||
            (words[i]&0x7fffu)!=((const u16 *)material)[26]) return 0;
        dir=found[1];
        if(dir==0) encoded=0;
        else if(dir==1) encoded=1;
        else if(dir==0xffffffffu) encoded=2;
        else return 0;
        if(*n>=capacity) return 0;
        r=&output[(*n)++];
        r->index=first+i;
        r->material_class_direction=id|(klass<<16)|(encoded<<24);
        r->t_lo=found[2];r->t_hi=found[3];
        r->l_lo=encoded?found[0x303000u/4]:0;
        r->l_hi=encoded?found[0x303000u/4+1]:0;
    }
    return 1;
}
int thermal_capture_row(volatile u32 *storage,const u32 *cells,const u16 *words,
                        u32 first,u32 count,thermal_record *output,u32 capacity,u32 module_base)
{
    u32 expected=0,n=0;
    int result=-1;
    if(!storage || !cells || !words || !output || !module_base ||
        !count || count>512 || first>=262144 || (first&511)+count>512 ||
        !capacity || capacity>512) return -1;
    if(!__atomic_compare_exchange_n(storage+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED)) return -2;
    if(!storage[17] || capture_span(storage,cells,words,first,count,output,capacity,module_base,&n))
        result=(int)n;
    __atomic_store_n(storage+16,0,__ATOMIC_RELEASE);
    return result;
}
/* words_stride is measured in WORDs; caller proves buffer length and the
 * exact relation between each row of serialized material and live cells.
 * All-or-nothing return contract: on error discard the entire output.
 */
int thermal_capture_image(volatile u32 *storage,const u32 *cells,const u16 *words,
                          u32 words_stride,thermal_record *output,u32 capacity,u32 module_base)
{
    u32 expected=0,n=0,y;
    int result=-1;
    if(!storage || !cells || !words || !output || !module_base ||
        words_stride<512 || words_stride>0x1fffffu ||
        !capacity || capacity>MAX_RECORDS) return -1;
    if(!__atomic_compare_exchange_n(storage+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED)) return -2;
    if(storage[17]) {
        for(y=0;y<512;++y)
            if(!capture_span(storage,cells+y*512u,words+y*words_stride,
                y*512u,512,output,capacity,module_base,&n)) goto done;
    }
    result=(int)n;
done:
    __atomic_store_n(storage+16,0,__ATOMIC_RELEASE);
    return result;
}
