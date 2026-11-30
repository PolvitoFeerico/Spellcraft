/* EXT-003 V25: capture one row span from an exclusively owned serialized image.
 * Not installed as a detour. Caller validates ownership, build and buffers.
 * No allocation, game calls, Lua, retained pointers, or writes to cell state.
 */
typedef unsigned int u32;
typedef unsigned short u16;
typedef struct { u32 index, material_class_direction, t_lo, t_hi, l_lo, l_hi; } thermal_record;

/* cells and words point to the first element of the same row span, not chunk base.
 * output is a disjoint caller-owned array of capacity records (1..512).
 * Return >=0 count; -1 malformed/inconsistent/overflow; -2 lock occupied.
 * On ANY negative result caller discards entire image capture, including previous rows.
 * Caller ensures source/serialized image cannot change across the whole capture.
 * V25 storage and module_base are actual validated process addresses (32-bit).
 */
int thermal_capture_row(volatile u32 *storage, const u32 *cells, const u16 *words,
                        u32 first, u32 count, thermal_record *output,
                        u32 capacity, u32 module_base)
{
    u32 expected=0, n=0, i;
    int result=-1;
    if (!storage || !cells || !words || !output || !module_base ||
        !count || count>512 || first>=262144 || (first&511)+count>512 ||
        !capacity || capacity>512) return -1;
    /* Same lock as V25 (+64); do not spin while serializing a chunk. */
    if (!__atomic_compare_exchange_n(storage+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED))
        return -2;
    if (!storage[17]) { result=0; goto done; }
    for (i=0;i<count;++i) {
        u32 p=cells[i], hash, k, klass, id, dir, encoded;
        const u32 *cell, *material;
        volatile u32 *entry;
        thermal_record *r;
        if (!p) continue;
        hash=((p>>2)*0x9e3779b1u)>>18;
        entry=storage+1024+hash*32;
        for (k=0;k<8 && entry[0]!=p;++k) entry+=4;
        if (k==8) continue;
        cell=(const u32 *)p;
        if (cell[0]==module_base+0xc0bb90u) klass=1;
        else if (cell[0]==module_base+0xc07bccu) klass=2;
        else continue; /* Other classes are outside persistence v1. */
        material=(const u32 *)cell[5];
        if (!material || material[14]!=klass) goto done;
        id=material[12];
        if (!id || id>65535 || !(words[i]&0x7fffu) ||
            (words[i]&0x7fffu)!=((const u16 *)material)[26]) goto done;
        dir=entry[1];
        if (dir==0) encoded=0;
        else if (dir==1) encoded=1;
        else if (dir==0xffffffffu) encoded=2;
        else goto done;
        if (n>=capacity) goto done;
        r=&output[n++];
        r->index=first+i;
        r->material_class_direction=id|(klass<<16)|(encoded<<24);
        r->t_lo=entry[2]; r->t_hi=entry[3];
        r->l_lo=encoded?entry[0x303000u/4]:0;
        r->l_hi=encoded?entry[0x303000u/4+1]:0;
    }
    result=(int)n;
done:
    __atomic_store_n(storage+16,0,__ATOMIC_RELEASE);
    return result;
}
