/* EXT-003 V40: restore a validated chunk image, not installed as a hook.
 * Caller owns the entire reconstructed grid, immutable input and disjoint scratch.
 * Runtime material IDs must be resolved from a validated SCTHERM2 palette.
 */
typedef unsigned int u32;
typedef struct { u32 index, material_class_direction, t_lo, t_hi, l_lo, l_hi; } thermal_record;
typedef struct { u32 reserved[131072], planned[131072]; } thermal_scratch;
static double number(u32 lo, u32 hi)
{
    union { u32 w[2]; double d; } v;
    v.w[0]=lo; v.w[1]=hi; return v.d;
}
static int finite(u32 hi) { return (hi&0x7ff00000u)!=0x7ff00000u; }
/* IEEE-754 bits of -273.15; no absolute .rodata reference in PE payload. */
static int valid_temperature(u32 lo,u32 hi) {
    return finite(hi) && (!(hi&0x80000000u) || hi<0xc0711266u ||
        (hi==0xc0711266u && lo<=0x66666666u));
}
/* cells has 262144 entries. Return count, -1 invalid/full, -2 busy.
 * No override is published on rejection. Requires exclusive grid ownership,
 * validated V25 storage/module base and all buffers, with no concurrent reset.
 */
int thermal_restore_cells(volatile u32 *storage, const u32 *cells,u32 area,
                          const thermal_record *records, u32 count,
                          thermal_scratch *scratch, u32 module_base)
{
    u32 i, used=0, expected=0;
    int result=-1;
    if (!storage || !cells || !records || !scratch || !module_base || !area || area>1048576u || count>131072 || count>area) return -1;
    if (!count) return 0;
    for (i=0;i<131072;++i) scratch->reserved[i]=0;
    if (!__atomic_compare_exchange_n(storage+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED)) return -2;
    /* Ordinary scan, sensible exchange and completed requests need not
     * prevent loading a newly reconstructed cell. The side lock serializes
     * all records; never restore over a pinned proposal or during conversion,
     * reset/expiry ownership, or quarantine. Caller owns the fresh image. */
    if (storage[18]==14 || storage[0x984004u/4] || storage[0x984008u/4] ||
        (storage[18]==1 && storage[19]==9)) goto done;
    for (i=0;i<count;++i) {
        const thermal_record *r=records+i;
        u32 index=r->index, id=r->material_class_direction&65535u;
        u32 klass=(r->material_class_direction>>16)&255u, dir=r->material_class_direction>>24;
        u32 p,bucket,k,slot=131072;
        const u32 *cell,*material;
        volatile u32 *rule,*cap;
        if (index>=area || (i && index<=records[i-1].index) || !id ||
            (klass!=1 && klass!=2 && klass!=3) || dir>2 || !finite(r->t_hi) || !finite(r->l_hi) ||
            !valid_temperature(r->t_lo,r->t_hi) || number(r->l_lo,r->l_hi)<0) goto done;
        if (!dir && (r->l_lo || r->l_hi)) goto done;
        p=cells[index]; if (!p || p==storage[38]) goto done;
        cell=(const u32 *)p;
        if (cell[0]!=module_base+(klass==1?0xc0bb90u:(klass==2?0xc07bccu:0xbf8a6cu))) goto done;
        material=(const u32 *)cell[5];
        if (!material || material[12]!=id || material[14]!=klass) goto done;
        cap=storage+0x904000u/4+id*2;
        if (!finite(cap[1]) || number(cap[0],cap[1])<=0) goto done;
        if (dir) {
            rule=storage+0x504000u/4+id*16+(dir==2?8:0);
            if (!rule[0] || rule[0]>65535 || rule[0]==id ||
                rule[2]!=r->t_lo || rule[3]!=r->t_hi || !finite(rule[5]) ||
                number(r->l_lo,r->l_hi)<=0 || number(r->l_lo,r->l_hi)>number(rule[4],rule[5]) ||
                rule[6]!=cap[0] || rule[7]!=cap[1]) goto done;
        }
        bucket=(((p>>2)*0x9e3779b1u)>>18)*8;
        for (k=bucket;k<bucket+8;++k) {
            u32 live=storage[1024+k*4];
            if (live==p || scratch->reserved[k]==p) goto done;
            if (!live && !scratch->reserved[k] && slot==131072) slot=k;
        }
        if (slot==131072) goto done;
        scratch->reserved[slot]=p; scratch->planned[used++]=slot;
    }
    /* All records and distinct free slots verified under the same lock. */
    for (i=0;i<count;++i) {
        u32 slot=scratch->planned[i],dir=records[i].material_class_direction>>24;
        volatile u32 *entry=storage+1024+slot*4;
        entry[1]=dir==2?0xffffffffu:dir;
        entry[2]=records[i].t_lo; entry[3]=records[i].t_hi;
        entry[0x303000u/4]=records[i].l_lo;
        entry[0x303000u/4+1]=records[i].l_hi;
        entry[0]=scratch->reserved[slot];
    }
    storage[17]=1;
    result=(int)count;
done:
    for (i=0;i<used;++i) scratch->reserved[scratch->planned[i]]=0;
    __atomic_store_n(storage+16,0,__ATOMIC_RELEASE);
    return result;
}

/* Keep V41 ordinary ABI; only the body integration calls the generalized entry. */
int thermal_restore_image(volatile u32 *storage,const u32 *cells,const thermal_record *records,
    u32 count,thermal_scratch *scratch,u32 module_base){
    return thermal_restore_cells(storage,cells,262144u,records,count,scratch,module_base);
}
