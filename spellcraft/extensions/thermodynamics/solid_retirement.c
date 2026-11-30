/* EXT-003 V27: directed completion of a single static-body retirement.
 * Not linked or installed. Call only in the original owner window, immediately
 * after the native insertion, before or after world removal as documented, with no intervening frame or
 * identity reuse. Caller establishes exclusive world ownership and build match.
 * No pointer to a retired object is dereferenced until found in a live list.
 */
typedef unsigned int u32;
typedef unsigned char u8;
typedef int i32;
typedef struct {
    u32 world, physics, old_body, id_lo, id_hi, old_cell;
    u32 liquid, material, t_lo, t_hi;
    i32 x, y;
} retirement_ticket;

static u32 word(u32 p, u32 o) { return *(const u32 *)(p+o); }
static u8 byte(u32 p, u32 o) { return *(const u8 *)(p+o); }
static int idle(u32 w, u32 p) {
    return !word(w,0x4f8) && !(byte(p,0x191d4)&2) &&
        !byte(p,0x191d8) && !byte(p,0x191d9);
}
static int vector_absent(u32 begin,u32 end,u32 stride,u32 limit,u32 old) {
    if (end<begin || end-begin>limit || (end-begin)%stride) return 0;
    if (begin!=end && (!begin || (begin&3))) return 0;
    for (;begin!=end;begin+=stride) {
        if (word(begin,0)==old || (stride==0x48 && word(begin,4)==old)) return 0;
    }
    return 1;
}
/* -1 invalid tree, 0 key absent, 1 maps to original body. */
static int listener_key(u32 base,u32 world,u32 physics,const retirement_ticket *t) {
    u32 object=word(world,0x538),sub,begin,end,listener,head,node,count,k;
    if (!object) return -1;
    sub=object+4;
    if (word(physics,0x19254)!=sub || word(sub,0)!=base+0xc146cc) return -1;
    begin=word(sub,0x50018); end=word(sub,0x5001c);
    if (!begin || end<begin || end-begin!=4) return -1;
    listener=word(begin,0);
    if (!listener || listener!=word(base,0xe23fcc) || word(listener,0)!=base+0xbec964) return -1;
    head=word(listener,4); count=word(listener,8);
    if (!head || byte(head,0xd)!=1) return -1;
    node=word(head,4);
    if (!count) return node==head?0:-1;
    if (!node || node==head) return -1;
    for (k=0;k<count && k<64;++k) {
        u32 lo,hi;
        if (node==head) return 0;
        if (!node || byte(node,0xd)!=0) return -1;
        lo=word(node,0x10); hi=word(node,0x14);
        if (hi==t->id_hi && lo==t->id_lo) return word(node,0x18)==t->old_body?1:-1;
        node=word(node,(hi>t->id_hi || (hi==t->id_hi && lo>t->id_lo))?0:8);
    }
    return node==head?0:-1;
}
static int target_live(u32 base,const retirement_ticket *t) {
    u32 w=t->world, table,chunk,grid,material,idx,materials;
    if (t->x<(i32)word(w,0x520) || t->x>=(i32)word(w,0x528) ||
        t->y<(i32)word(w,0x524) || t->y>=(i32)word(w,0x52c)) return 0;
    table=word(w,0x508);
    if (!table) return 0;
    idx=(((u32)(t->y>>9)-256u)&511u)*512u+(((u32)(t->x>>9)-256u)&511u);
    chunk=word(table,idx*4);
    if (!chunk || !(grid=word(chunk,0))) return 0;
    idx=((u32)t->y&511u)*512u+((u32)t->x&511u);
    if (word(grid,idx*4)!=t->liquid || word(t->liquid,0)!=base+0xc0bb90 ||
        word(t->liquid,0x3c) || word(t->liquid,0x18)!=(u32)t->x ||
        word(t->liquid,0x1c)!=(u32)t->y) return 0;
    material=word(t->liquid,0x14);
    materials=word(w,0x53c);
    return material && materials && t->material<word(materials,0x24) &&
        material==word(materials,0x18)+t->material*0x290u &&
        word(material,0x38)==1 && word(material,0x30)==t->material;
}
static volatile u32 *bucket(volatile u32 *storage,u32 p) {
    return storage+1024+((((p>>2)*0x9e3779b1u)>>18)*32);
}
/* -2 lock occupied, 0 bad identity/temperature, 1 exact published destination. */
static int thermal_live(volatile u32 *storage,const retirement_ticket *t,int require_old_absent) {
    u32 expected=0,k,found=0,old=0;
    volatile u32 *entry;
    if (!__atomic_compare_exchange_n(storage+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED)) return -2;
    if (storage[17]) {
        entry=bucket(storage,t->liquid);
        for(k=0;k<8;++k,entry+=4) if(entry[0]==t->liquid) {
            if (entry[1] || entry[2]!=t->t_lo || entry[3]!=t->t_hi) {found=0;break;}
            ++found;
        }
        entry=bucket(storage,t->old_cell);
        for(k=0;k<8;++k,entry+=4) if(entry[0]==t->old_cell) ++old;
    }
    __atomic_store_n(storage+16,0,__ATOMIC_RELEASE);
    return found==1 && (require_old_absent?!old:old<=1);
}
static int ticket_valid(u32 base,volatile u32 *storage,const retirement_ticket *t) {
    if (!base || !storage || !t || !t->world || !t->physics ||
        !t->old_body || !t->old_cell || !t->liquid || t->old_cell==t->liquid ||
        !(t->id_lo|t->id_hi) || (t->id_lo==0xffffffffu && t->id_hi==0xffffffffu) ||
        !t->material || t->material>65535 || (t->t_hi&0x7ff00000u)==0x7ff00000u ||
        t->t_hi>0xc0711266u || (t->t_hi==0xc0711266u && t->t_lo>0x66666666u)) return 0;
    return 1;
}

/* -1 invalid/recycled identity; 0 absent; 1 exact live member. */
static int physical_membership(const retirement_ticket *t) {
    u32 p=t->physics,body,prev=0,count,k,found=0;
    count=word(p,0x19234); body=word(p,0x1922c);
    if (count>65536) return -1;
    for(k=0;k<count;++k) {
        int same_id;
        if (!body || word(body,0xb4)!=prev) return -1;
        same_id=word(body,0x110)==t->id_lo && word(body,0x114)==t->id_hi;
        if (body==t->old_body) { if(!same_id || ++found!=1) return -1; }
        else if (same_id) return -1;
        prev=body; body=word(body,0xb8);
    }
    if (body) return -1;
    return (int)found;
}

/* 1 complete; 2 eligible for ONE directed physical completion; 0 uncertain;
 * -2 thermal lock occupied. No changes except acquiring/releasing side lock.
 * Eligibility is not an ownership proof and is not a general rollback.
 */
int thermal_solid_retirement_status(u32 base,volatile u32 *storage,const retirement_ticket *t) {
    u32 w,p,body,fixture;
    int found,map,heat;
    if (!ticket_valid(base,storage,t)) return 0;
    w=t->world; p=t->physics;
    if (word(w,0)!=base+0xc013bc || word(w,0x530)!=p || !idle(w,p) || word(w,0x5a0)) return 0;
    if (!target_live(base,t)) return 0;
    if (!vector_absent(word(w,0x560),word(w,0x564),4,0x40000,t->old_body) ||
        !vector_absent(word(w,0x578),word(w,0x57c),0x48,0x48000,t->old_body)) return 0;
    found=physical_membership(t);
    if (found<0) return 0;
    map=listener_key(base,w,p,t);
    if (map!=(int)found) return 0;
    if (found) {
        body=t->old_body; /* Proven member with matching logical identity. */
        if (word(body,8) || word(body,0xb0)!=p || word(body,0x11c) || byte(body,0x119)!=1 ||
            word(body,0xc4) || word(body,0xc8) || word(body,0xc0)!=1) return 0;
        fixture=word(body,0xbc);
        if (!fixture || word(fixture,8) || word(fixture,0xc)!=body) return 0;
    }
    heat=thermal_live(storage,t,1);
    if (heat!=1) return heat;
    if (!idle(w,p) || word(w,0x5a0) || !target_live(base,t)) return 0;
    return found?2:1;
}
/* Native thiscall: ECX physics, one stack arg body, RET 4, AL boolean.
 * The caller must guarantee no reentry/reuse between checks and this call.
 * Never invoke twice or carry the ticket into another frame. Does not create
 * or insert a liquid; it only completes a world retirement already performed.
 */
int thermal_solid_finish_retirement(u32 base,volatile u32 *storage,const retirement_ticket *t) {
    typedef u8 (__attribute__((thiscall)) *remove_body)(u32,u32);
    int state=thermal_solid_retirement_status(base,storage,t);
    u8 result;
    if (state!=2) return state;
    result=((remove_body)(base+0x5bf200))(t->physics,t->old_body);
    /* A native return alone never establishes completion. No second call. */
    state=thermal_solid_retirement_status(base,storage,t);
    return result && state==1?1:0;
}

/* The world pending map must contain exactly the original body and cell.
 * The single-node tree and vector are checked without creating an entry.
 */
static int pending_exact(const retirement_ticket *t) {
    u32 head,node,begin,end,capacity;
    if (word(t->world,0x5a0)!=1) return 0;
    head=word(t->world,0x59c);
    if (!head || byte(head,0xd)!=1) return 0;
    node=word(head,4);
    if (!node || node==head || byte(node,0xd)!=0 ||
        word(head,0)!=node || word(head,8)!=node ||
        word(node,0)!=head || word(node,4)!=head || word(node,8)!=head ||
        word(node,0x10)!=t->old_body) return 0;
    begin=word(node,0x14); end=word(node,0x18); capacity=word(node,0x1c);
    return begin && !(begin&3) && end>begin && end-begin==4 &&
        capacity>=end && !(capacity&3) && word(begin,0)==t->old_cell;
}

static int world_contains_once(const retirement_ticket *t) {
    u32 begin=word(t->world,0x560),end=word(t->world,0x564),found=0;
    if (!begin || (begin&3) || end<=begin || end-begin>0x40000 || ((end-begin)&3)) return 0;
    for (;begin!=end;begin+=4) if (word(begin,0)==t->old_body && ++found>1) return 0;
    return found==1;
}

/* Immediately after successful insertion and BEFORE world removal.
 * 1 exact pending handoff; 0 uncertain; -2 side lock occupied.
 * The caller still owns the exclusive world window. No game calls here.
 */
int thermal_solid_pending_status(u32 base,volatile u32 *storage,const retirement_ticket *t,u32 source_id) {
    u32 w,p,body,association,begin,end,material,materials,fixture;
    int heat;
    if (!ticket_valid(base,storage,t) || !source_id || source_id>65535 || source_id==t->material) return 0;
    w=t->world; p=t->physics;
    if (word(w,0)!=base+0xc013bc || word(w,0x530)!=p || !idle(w,p) ||
        !target_live(base,t) || !pending_exact(t) || !world_contains_once(t) ||
        !vector_absent(word(w,0x578),word(w,0x57c),0x48,0x48000,t->old_body) ||
        physical_membership(t)!=1 || listener_key(base,w,p,t)!=1) return 0;
    body=t->old_body; /* Current member of both world and physics lists. */
    if (word(body,8) || word(body,0xb0)!=p || byte(body,0x119) ||
        word(body,0xc4) || word(body,0xc8) || word(body,0xc0)!=1) return 0;
    fixture=word(body,0xbc);
    if (!fixture || word(fixture,8) || word(fixture,0xc)!=body) return 0;
    association=word(body,0x11c);
    if (!association || word(association,0)!=body) return 0;
    begin=word(association,4); end=word(association,8);
    if (!begin || (begin&3) || end<=begin || end-begin!=4 ||
        word(association,0xc)<end || word(begin,0)!=t->old_cell) return 0;
    /* The old cell is still owned by this association, not by the grid slot. */
    if (word(t->old_cell,0)!=base+0xbf8a6c || word(t->old_cell,0x18)!=body ||
        word(t->old_cell,0x38)!=t->id_lo || word(t->old_cell,0x3c)!=t->id_hi ||
        word(t->old_cell,0x48)!=(u32)t->x || word(t->old_cell,0x4c)!=(u32)t->y) return 0;
    material=word(t->old_cell,0x14); materials=word(w,0x53c);
    if (!material || !materials || source_id>=word(materials,0x24) ||
        material!=word(materials,0x18)+source_id*0x290u || word(material,0x30)!=source_id ||
        word(material,0x38)!=3 || word(material,0x204) || byte(material,0x1af)) return 0;
    heat=thermal_live(storage,t,0);
    if (heat!=1) return heat;
    if (word(w,0x530)!=p || !idle(w,p) || !pending_exact(t) || !target_live(base,t)) return 0;
    return 1;
}

/* Published-liquid handoff. Never call if insertion returned false or the
 * original exclusive owner window has ended. Never retry this function.
 * 1 confirmed retirement in the checked structures; 0 uncertain publication.
 * The caller must report uncertainty as converted_unconfirmed (14) and must
 * still perform the normal destination notification and final verification.
 */
int thermal_solid_retire_published(u32 base,volatile u32 *storage,const retirement_ticket *t,u32 source_id) {
    typedef u8 (__attribute__((thiscall)) *remove_world_body)(u32,u32);
    if (thermal_solid_pending_status(base,storage,t,source_id)!=1) return 0;
    /* The world routine owns the old body and cancels its precise pending entry. */
    if (!((remove_world_body)(base+0x31c780))(t->world,t->old_body)) return 0;
    return thermal_solid_finish_retirement(base,storage,t)==1;
}
