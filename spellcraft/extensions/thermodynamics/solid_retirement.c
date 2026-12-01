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
/* A live proxy is a leaf of this physics world's broadphase tree. Check its
 * ancestry and local sibling links without calling the engine or acquiring
 * its locks. This is not a full subtree or concurrent lifetime validation. */
static int proxy_tree_ready(u32 physics,u32 proxy) {
    u32 tree=physics+0x191dc,nodes=word(tree,4),cap=word(tree,0xc);
    u32 root=word(tree,0),used=word(tree,8),leaves=word(tree,0x1c);
    u32 moves=word(tree,0x20),move_cap=word(tree,0x24),move_count=word(tree,0x28);
    u32 id=word(proxy,0x28),node,parent,left,right,sibling,height,sh,ph,k;
    if (!nodes || (nodes&3) || !cap || cap>(0xffffffffu-nodes)/0x38u ||
        !used || used>cap || !leaves || leaves>used || root>=cap || id>=cap) return 0;
    if (move_count>move_cap || move_cap>0x7fffffffu ||
        (move_cap && (!moves || (moves&3) || move_cap>(0xffffffffu-moves)/4u))) return 0;
    node=nodes+id*0x38u;
    if (word(node,0x20)!=proxy || word(node,0x28)!=0xffffffffu ||
        word(node,0x2c)!=0xffffffffu || word(node,0x30)) return 0;
    for (k=0;k<64 && k<used;++k) {
        parent=word(node,0x24);
        if (id==root) return parent==0xffffffffu;
        if (parent>=cap || parent==id) return 0;
        height=word(node,0x30);
        node=nodes+parent*0x38u;
        left=word(node,0x28); right=word(node,0x2c);
        if (left>=cap || right>=cap || left==right || left==parent || right==parent ||
            (left!=id && right!=id)) return 0;
        sibling=nodes+(left==id?right:left)*0x38u;
        sh=word(sibling,0x30); ph=word(node,0x30);
        if (word(sibling,0x24)!=parent || sh>=64 || height>=64 ||
            ph!=(sh>height?sh:height)+1) return 0;
        id=parent;
    }
    return 0;
}
/* Only after the caller proves the body is live in the exclusive owner window.
 * This checks the supported polygon dispatch and local proxy layout, not
 * complete broadphase subtree validity or pointer lifetime. Never call unknown virtuals. */
static int fixture_polygon_ready(u32 base,u32 fixture,u32 body) {
    u32 shape,vertices,proxy,count;
    if (!fixture || (fixture&3) || word(fixture,8) || word(fixture,0xc)!=body) return 0;
    shape=word(fixture,0x10);
    if (!shape || (shape&3) || word(shape,0)!=base+0xc07ae0 || word(shape,8)!=2) return 0;
    vertices=word(shape,0x148);
    if (vertices<3 || vertices>8) return 0;
    proxy=word(fixture,0x28); count=word(fixture,0x2c);
    if (!proxy || (proxy&3) || count>1) return 0;
    return !count || (word(proxy,0x20)==fixture && !word(proxy,0x24) &&
        proxy_tree_ready(word(body,0xb0),proxy));
}
/* Necessary active-world check, NOT a lock or a lifetime guarantee.
 * Only in the original owner window on the verified executable. Never call
 * the lazy singleton getter or dereference a world from a mismatched ticket. */
static int world_phase_ready(u32 base,u32 w) {
    u32 owner,platform,singleton,coordinator;
    if (!base || !w || *(const volatile u8 *)(base+0xe04ba4)) return 0;
    platform=base+0xe21bc0;
    if (word(platform,0)!=base+0xc5286c) return 0;
    owner=word(base,0xe04bc0);
    if (!owner || word(platform,4)!=owner || word(owner,0)!=base+0xc0cde0 ||
        word(owner,0x38)) return 0;
    singleton=word(base,0xe2374c);
    coordinator=word(owner,0x20);
    return singleton && coordinator && word(singleton,0xc)==coordinator &&
        word(singleton,0x10)==w && word(coordinator,0x44)==w;
}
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
static volatile u32 *current_slot(const retirement_ticket *t) {
    u32 w=t->world, table,chunk,grid,idx;
    if (t->x<(i32)word(w,0x520) || t->x>=(i32)word(w,0x528) ||
        t->y<(i32)word(w,0x524) || t->y>=(i32)word(w,0x52c)) return 0;
    table=word(w,0x508);
    if (!table) return 0;
    idx=(((u32)(t->y>>9)-256u)&511u)*512u+(((u32)(t->x>>9)-256u)&511u);
    chunk=word(table,idx*4);
    if (!chunk || !(grid=word(chunk,0))) return 0;
    idx=((u32)t->y&511u)*512u+((u32)t->x&511u);
    return (volatile u32 *)(grid+idx*4);
}
static u32 current_cell(const retirement_ticket *t) {
    volatile u32 *slot=current_slot(t);
    return slot?*slot:0;
}
/* V38: historical liquid field also holds a CGasCell. */
static int liquid_matches(u32 base,const retirement_ticket *t) {
    u32 w=t->world,material,materials,klass,cell=t->liquid,vt;
    if (!cell || (cell&3)) return 0;
    vt=word(cell,0);
    if(vt==base+0xc0bb90) {
        if(word(cell,0x3c) || word(cell,0x18)!=(u32)t->x ||
            word(cell,0x1c)!=(u32)t->y) return 0;
        klass=1;
    } else if(vt==base+0xc07bcc) {
        if(word(cell,0x20)!=(u32)t->x || word(cell,0x24)!=(u32)t->y) return 0;
        klass=2;
    } else return 0;
    material=word(cell,0x14);materials=word(w,0x53c);
    return material && materials && t->material && t->material<=65535 &&
        t->material<word(materials,0x24) &&
        material==word(materials,0x18)+t->material*0x290u &&
        word(material,0x38)==klass && word(material,0x30)==t->material;
}
static int solid_cooling(volatile u32 *s) {
    return s[37]==3 && (s[36]==1 || s[36]==2);
}
static int solid_heating(volatile u32 *s) {
    return s[36]==3 && (s[37]==1 || s[37]==2);
}
static int target_live(u32 base,const retirement_ticket *t) {
    return t->liquid && current_cell(t)==t->liquid && liquid_matches(base,t);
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
    return world_phase_ready(base,t->world);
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
        if ((word(body,8)!=0 && word(body,8)!=2) ||
            word(body,0xb0)!=p || word(body,0x11c) || byte(body,0x119)!=1 ||
            word(body,0xc4) || word(body,0xc8) || word(body,0xc0)!=1) return 0;
        fixture=word(body,0xbc);
        if (!fixture_polygon_ready(base,fixture,body)) return 0;
    }
    heat=thermal_live(storage,t,1);
    if (heat!=1) return heat;
    if (!world_phase_ready(base,w) || !idle(w,p) || word(w,0x5a0) || !target_live(base,t)) return 0;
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

/* Caller established current body membership and cell association lifetime. */
static int source_attached(u32 base,const retirement_ticket *t,u32 source_id) {
    u32 w=t->world,p=t->physics,body,association,begin,end,material,materials,fixture;
    body=t->old_body; /* Current member of both world and physics lists. */
    if ((word(body,8)!=0 && word(body,8)!=2) ||
        word(body,0xb0)!=p || byte(body,0x119) ||
        word(body,0xc4) || word(body,0xc8) || word(body,0xc0)!=1) return 0;
    fixture=word(body,0xbc);
    if (!fixture_polygon_ready(base,fixture,body)) return 0;
    association=word(body,0x11c);
    if (!association || word(association,0)!=body) return 0;
    begin=word(association,4); end=word(association,8);
    if (!begin || (begin&3) || end<=begin || end-begin!=4 ||
        word(association,0xc)<end || word(begin,0)!=t->old_cell) return 0;
    /* Association owns the old cell; the caller separately checks the slot. */
    if (word(t->old_cell,0)!=base+0xbf8a6c || word(t->old_cell,0x18)!=body ||
        word(t->old_cell,0x38)!=t->id_lo || word(t->old_cell,0x3c)!=t->id_hi ||
        word(t->old_cell,0x48)!=(u32)t->x || word(t->old_cell,0x4c)!=(u32)t->y) return 0;
    material=word(t->old_cell,0x14); materials=word(w,0x53c);
    if (!material || !materials || source_id>=word(materials,0x24) ||
        material!=word(materials,0x18)+source_id*0x290u || word(material,0x30)!=source_id ||
        word(material,0x38)!=3 || word(material,0x204) || byte(material,0x1af) ||
        word(body,8)!=((i32)word(material,0x1a4)>0?0u:2u)) return 0;
    return 1;
}

/* Immediately after successful insertion and BEFORE world removal.
 * 1 exact pending handoff; 0 uncertain; -2 side lock occupied.
 * The caller still owns the exclusive world window. No game calls here.
 */
int thermal_solid_pending_status(u32 base,volatile u32 *storage,const retirement_ticket *t,u32 source_id) {
    u32 w,p;
    int heat;
    if (!ticket_valid(base,storage,t) || !source_id || source_id>65535 || source_id==t->material) return 0;
    w=t->world; p=t->physics;
    if (word(w,0)!=base+0xc013bc || word(w,0x530)!=p || !idle(w,p) ||
        !target_live(base,t) || !pending_exact(t) || !world_contains_once(t) ||
        !vector_absent(word(w,0x578),word(w,0x57c),0x48,0x48000,t->old_body) ||
        physical_membership(t)!=1 || listener_key(base,w,p,t)!=1) return 0;
    if (!source_attached(base,t,source_id)) return 0;
    heat=thermal_live(storage,t,0);
    if (heat!=1) return heat;
    if (!world_phase_ready(base,w) || word(w,0x530)!=p || !idle(w,p) || !pending_exact(t) || !target_live(base,t)) return 0;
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
    if (!((remove_world_body)(base+0x31c780))(t->world,t->old_body) || storage[0x984008/4]) return 0;
    return thermal_solid_finish_retirement(base,storage,t)==1;
}

/* Private preparation: a future, dedicated mutation dispatcher must own the
 * same world window across preparation, insertion (or discard), and retirement.
 * The read-only preflight dispatcher must never call this function.
 */
typedef union { double value; u32 words[2]; } thermal_double;

typedef struct {
    u32 record, t_lo, t_hi, l_lo, l_hi, q_lo, q_hi, threshold_lo, threshold_hi;
    u32 capacity_lo, capacity_hi, limit_lo, limit_hi, source_capacity_lo, source_capacity_hi;
} fusion_snapshot;

static int finite_double(thermal_double v) {
    return (v.words[1]&0x7ff00000u)!=0x7ff00000u;
}
/* IEEE-754 little-endian finite Celsius, without an absolute .rodata load. */
static int valid_celsius(thermal_double v) {
    return finite_double(v) && (v.words[1]<0xc0711266u ||
        (v.words[1]==0xc0711266u && v.words[0]<=0x66666666u));
}
static thermal_double load_double(const volatile u32 *p) {
    thermal_double v;
    v.words[0]=p[0]; v.words[1]=p[1];
    return v;
}
static int source_ready(u32 base,const retirement_ticket *t,u32 source_id) {
    u32 w=t->world,p=t->physics;
    return world_phase_ready(base,w) && word(w,0)==base+0xc013bc && word(w,0x530)==p && idle(w,p) &&
        !word(w,0x5a0) && current_cell(t)==t->old_cell &&
        world_contains_once(t) && physical_membership(t)==1 && listener_key(base,w,p,t)==1 &&
        vector_absent(word(w,0x578),word(w,0x57c),0x48,0x48000,t->old_body) &&
        source_attached(base,t,source_id);
}

/* Called with the side lock held. Only the same live, positive latent solid
 * proposal is accepted; a later dispatcher must distinguish its mutation
 * request from the existing read-only eligibility request. Mode 6 is reserved
 * here for that future private dispatcher; V27 never publishes mode 6.
 */
static int fusion_proposal(volatile u32 *s,const retirement_ticket *t,u32 source_id,
                           fusion_snapshot *out,thermal_double *temperature) {
    volatile u32 *r,*entry,*dest,*cap;
    thermal_double threshold,limit,progress,excess,capacity,source_capacity,value;
    u32 k,found=0,direction=s[0x444/4];
    int cooling=solid_cooling(s);
    u32 sign=cooling?0xffffffffu:1u;
    if (!s[17] || s[18]!=1 || s[19]!=9 || s[0x458/4]!=6 || s[0x468/4]!=t->world ||
        s[20]!=(u32)t->x || s[21]!=(u32)t->y ||
        (!cooling && !solid_heating(s)) ||
        s[38]!=t->old_cell || s[49]!=t->material || s[50]!=source_id ||
        s[51]!=source_id || s[58]!=sign || (direction && direction!=sign)) return 0;
    entry=bucket(s,t->old_cell);
    r=0;
    for(k=0;k<8;++k,entry+=4) if(entry[0]==t->old_cell) {r=entry;++found;}
    /* A proposal may reach the threshold in one energy operation, starting
     * from a default profile or a sensible override with no latent progress.
     * The captured record pointer and bits must still be exact. Never read
     * latent storage via the implicit profile (it has a different layout). */
    if (found>1) return 0;
    if (!found) {
        r=s+0x201000/4+source_id*4;
        if (r[0]!=1 || direction) return 0;
    }
    if ((u32)r!=s[0x440/4] || r[1]!=direction || r[2]!=s[0x448/4] ||
        r[3]!=s[0x44c/4]) return 0;
    progress.words[0]=0; progress.words[1]=0;
    if (direction) {
        if (!found || r[0x303000/4]!=s[0x450/4] ||
            r[0x303004/4]!=s[0x454/4]) return 0;
        progress=load_double(r+0x303000/4);
    }
    entry=s+0x504000/4+source_id*16+(cooling?8:0);
    if (entry[0]!=t->material || entry[2]!=s[22] || entry[3]!=s[23] ||
        (direction && (entry[2]!=r[2] || entry[3]!=r[3])) ||
        !valid_celsius(load_double(r+2))) return 0;
    threshold=load_double(entry+2); limit=load_double(entry+4);
    source_capacity=load_double(entry+6);
    excess=load_double(s+56); cap=s+0x904000/4+t->material*2; capacity=load_double(cap);
    if (!valid_celsius(threshold) || !finite_double(limit) ||
        limit.value<0 || !finite_double(progress) ||
        (direction && progress.value<=0) || progress.value>limit.value ||
        !finite_double(excess) || (cooling?excess.value>0:excess.value<0) ||
        !finite_double(capacity) || capacity.value<=0 ||
        !finite_double(source_capacity) || source_capacity.value<=0) return 0;
    cap=s+0x904000/4+source_id*2;
    if (cap[0]!=source_capacity.words[0] || cap[1]!=source_capacity.words[1]) return 0;
    dest=s+0x504000/4+t->material*16;
    if ((dest[0] && (dest[6]!=capacity.words[0] || dest[7]!=capacity.words[1])) ||
        (dest[8] && (dest[14]!=capacity.words[0] || dest[15]!=capacity.words[1]))) return 0;
    value.value=threshold.value+excess.value/capacity.value;
    if (!valid_celsius(value)) return 0;
    if ((cooling || s[30]==4) &&
        (capacity.words[0]!=s[0x460/4] || capacity.words[1]!=s[0x464/4])) return 0;
    if (cooling) {
        if (dest[8]) {
            thermal_double next=load_double(dest+10);
            if (!valid_celsius(next) || value.value<next.value) return 0;
        }
    } else if (dest[0]) {
        thermal_double next=load_double(dest+2);
        if (!finite_double(next) || value.value>next.value) return 0;
    }
    out->record=(u32)r; out->t_lo=r[2]; out->t_hi=r[3];
    out->l_lo=progress.words[0]; out->l_hi=progress.words[1];
    out->q_lo=excess.words[0]; out->q_hi=excess.words[1];
    out->threshold_lo=threshold.words[0]; out->threshold_hi=threshold.words[1];
    out->capacity_lo=capacity.words[0]; out->capacity_hi=capacity.words[1];
    out->limit_lo=limit.words[0]; out->limit_hi=limit.words[1];
    out->source_capacity_lo=source_capacity.words[0]; out->source_capacity_hi=source_capacity.words[1];
    *temperature=value;
    return 1;
}
static int same_snapshot(const fusion_snapshot *a,const fusion_snapshot *b) {
    return a->record==b->record && a->t_lo==b->t_lo && a->t_hi==b->t_hi &&
        a->l_lo==b->l_lo && a->l_hi==b->l_hi && a->q_lo==b->q_lo && a->q_hi==b->q_hi &&
        a->threshold_lo==b->threshold_lo && a->threshold_hi==b->threshold_hi &&
        a->capacity_lo==b->capacity_lo && a->capacity_hi==b->capacity_hi &&
        a->limit_lo==b->limit_lo && a->limit_hi==b->limit_hi &&
        a->source_capacity_lo==b->source_capacity_lo && a->source_capacity_hi==b->source_capacity_hi;
}
static int try_lock(volatile u32 *s) {
    u32 expected=0;
    return __atomic_compare_exchange_n(s+16,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED);
}
static void unlock(volatile u32 *s) { __atomic_store_n(s+16,0,__ATOMIC_RELEASE); }
static int record_absent(volatile u32 *s,u32 object) {
    volatile u32 *entry;
    u32 k;
    int absent;
    if (!try_lock(s)) return 0;
    absent=s[17]!=0;
    entry=bucket(s,object);
    for(k=0;k<8;++k,entry+=4) if(entry[0]==object) absent=0;
    unlock(s);
    return absent;
}

/* Only for a freshly returned, still private factory object. Caller has not
 * called insertion. Native destruction invalidates any reserved thermal entry.
 */
static void discard_private(u32 object) {
    typedef void (__attribute__((thiscall)) *cleanup)(u32);
    typedef void (__attribute__((thiscall)) *destroy)(u32,u32);
    ((cleanup)word(word(object,0),0x9c))(object);
    ((destroy)word(word(object,0),0))(object,1);
}

/* 1 prepared (caller owns liquid and reservation); 0 rejected without insertion;
 * -2 lock busy before creation; 14 ownership/cleanup uncertain, do not replay.
 * No insertion or old-body retirement is performed here. On 1 the caller must
 * immediately transfer ownership to insertion or discard while still private.
 * Assumes same exclusive owner window and correct FP environment as cross_apply.
 */
int thermal_solid_prepare_liquid(u32 base,volatile u32 *storage,retirement_ticket *t,u32 source_id) {
    typedef u32 (__attribute__((thiscall)) *factory)(u32,i32,i32,u32,u32);
    fusion_snapshot before,after;
    thermal_double temp,again;
    u32 materials,material,object,k;
    volatile u32 *entry,*free_entry=0;
    int result=0;
    if (!base || !storage || !t || !t->world || !t->physics || !t->old_body || !t->old_cell || t->liquid ||
        !(t->id_lo|t->id_hi) || (t->id_lo==0xffffffffu && t->id_hi==0xffffffffu) ||
        !source_id || source_id>65535 || !t->material || t->material>65535 || source_id==t->material) return 0;
    if (!source_ready(base,t,source_id)) return 0;
    materials=word(t->world,0x53c);
    if (!materials || t->material>=word(materials,0x24) || !word(materials,0x18)) return 0;
    material=word(materials,0x18)+t->material*0x290u;
    if (word(material,0x30)!=t->material || word(material,0x38)!=storage[37] ||
        (storage[37]!=1 && storage[37]!=2) || byte(material,0x8c)) return 0;
    if (!try_lock(storage)) return -2;
    k=fusion_proposal(storage,t,source_id,&before,&temp);
    unlock(storage);
    if (!k) return 0;
    object=((factory)(base+0x3048c0))(t->world,t->x,t->y,material,0);
    if (storage[0x984008/4]) return 14;
    if (!object) return 0;
    /* Never destroy a returned identity if its private ownership is ambiguous. */
    if (!world_phase_ready(base,t->world) || object==t->old_cell || current_cell(t)==object) return 14;
    t->liquid=object;
    if (!source_ready(base,t,source_id) || !liquid_matches(base,t) || word(object,0x14)!=material) {
        result=14; goto reject;
    }
    if (!try_lock(storage)) { result=14; goto reject; }
    if (!fusion_proposal(storage,t,source_id,&after,&again) || !same_snapshot(&before,&after) ||
        temp.words[0]!=again.words[0] || temp.words[1]!=again.words[1]) { result=14; goto reject_locked; }
    entry=bucket(storage,object);
    for(k=0;k<8;++k,entry+=4) {
        if(entry[0]==object) goto uncertain_locked;
        if(!entry[0] && !free_entry) free_entry=entry;
    }
    if(!free_entry) goto reject_locked;
    t->t_lo=temp.words[0]; t->t_hi=temp.words[1];
    free_entry[2]=t->t_lo; free_entry[3]=t->t_hi;
    free_entry[0x303000/4]=0; free_entry[0x303004/4]=0;
    free_entry[1]=0; free_entry[0]=object;
    unlock(storage);
    return 1;
uncertain_locked:
    unlock(storage);
    return 14;
reject_locked:
    unlock(storage);
reject:
    if (!world_phase_ready(base,t->world) || current_cell(t)!=t->old_cell || !liquid_matches(base,t)) return 14;
    discard_private(object); t->liquid=0;
    return record_absent(storage,object)?result:14;
}

/* Explicit pre-insertion discard only; never use after calling insertion. */
int thermal_solid_discard_prepared(u32 base,volatile u32 *storage,retirement_ticket *t) {
    u32 object;
    if (!ticket_valid(base,storage,t) || current_cell(t)!=t->old_cell ||
        !liquid_matches(base,t) || thermal_live(storage,t,0)!=1) return 0;
    object=t->liquid;
    discard_private(object);
    t->liquid=0;
    return record_absent(storage,object);
}

/* One synchronous owner transaction. This entry is NOT installed in V27.
 * The caller supplies a fresh ticket, owns the world exclusively across every
 * native call, and controls the floating-point environment. No ticket survives
 * this invocation. Returns native terminal status 5, 12 or 14. No mailbox
 * publication, retries or repair across frames. A failure before insertion may
 * be classified as 5 only if the original state and private cleanup agree.
 */
int thermal_solid_execute(u32 base,volatile u32 *storage,retirement_ticket *t,u32 source_id) {
    typedef u8 (__attribute__((thiscall)) *insert_cell)(u32,i32,i32,u32,u32);
    typedef void (__attribute__((thiscall)) *notify_cell)(u32,i32,i32,u32);
    fusion_snapshot before,after;
    thermal_double temp,again;
    u32 object,w;
    int prepared,valid,retired;
    if (!base || !storage || !t || !(w=t->world) || !t->physics || t->liquid ||
        !source_id || source_id>65535 || !t->material || t->material>65535 ||
        source_id==t->material || !t->old_body || !t->old_cell ||
        !(t->id_lo|t->id_hi) || (t->id_lo==0xffffffffu && t->id_hi==0xffffffffu)) return 5;
    if (!source_ready(base,t,source_id) || !word(w,0x5d0) ||
        !word(word(w,0x5d0),0x40) || !try_lock(storage)) return 5;
    valid=fusion_proposal(storage,t,source_id,&before,&temp);
    unlock(storage);
    if (!valid) return 5;
    prepared=thermal_solid_prepare_liquid(base,storage,t,source_id);
    if (prepared!=1) {
        if (prepared==14 || t->liquid || !source_ready(base,t,source_id) || !try_lock(storage)) return 14;
        valid=fusion_proposal(storage,t,source_id,&after,&again) && same_snapshot(&before,&after);
        unlock(storage);
        return valid?5:14;
    }
    object=t->liquid;
    /* Last reversible check. Do not attempt cleanup if source ownership or
     * destination lifetime became uncertain. No engine calls under side lock. */
    if (!source_ready(base,t,source_id) || !liquid_matches(base,t)) return 14;
    if (!try_lock(storage)) return 14;
    valid=fusion_proposal(storage,t,source_id,&after,&again) && same_snapshot(&before,&after) &&
        temp.words[0]==t->t_lo && temp.words[1]==t->t_hi &&
        again.words[0]==t->t_lo && again.words[1]==t->t_hi;
    unlock(storage);
    if (!valid || !world_phase_ready(base,w) || thermal_live(storage,t,0)!=1 || !word(w,0x5d0) ||
        !word(word(w,0x5d0),0x40)) {
        /* Reservation may be lost, so use the private-discard contract only. */
        (void)thermal_solid_discard_prepared(base,storage,t);
        return 14;
    }
    /* Ownership transfers here even when insertion returns false. Never call
     * discard_private or dereference the returned object on that failure path. */
    if (!((insert_cell)(base+0x31b080))(w,t->x,t->y,object,0)) {
        t->liquid=0;
        if (!source_ready(base,t,source_id) || !record_absent(storage,object) || !try_lock(storage)) return 14;
        valid=fusion_proposal(storage,t,source_id,&after,&again) && same_snapshot(&before,&after);
        unlock(storage);
        return valid?5:14;
    }
    if (storage[0x984008/4]) return 14;
    retired=thermal_solid_retire_published(base,storage,t,source_id);
    if (storage[0x984008/4]) return 14;
    /* Match ordinary creation notification only if the destination still
     * belongs to this world. A successful notification is not a rollback. */
    if (!world_phase_ready(base,w) || word(w,0)!=base+0xc013bc || word(w,0x530)!=t->physics ||
        !idle(w,t->physics) || !target_live(base,t) || !word(w,0x5d0) ||
        !word(word(w,0x5d0),0x40)) return 14;
    ((notify_cell)(base+0x318bb0))(w,t->x,t->y,1);
    if (!retired) return 14;
    return thermal_solid_retirement_status(base,storage,t)==1?12:14;
}



/* V33: melt one cell of a bounded body while the remaining cells constitute
 * ONE 4-connected component. Native fragmentation keeps the original body and
 * cell pointers in this branch. Do not allow singleton debris or multiple
 * components (those native paths can recreate or destroy survivors).
 * All scratch is private and freed in the same owner window. */
#define MULTI_BUDGET 67108864u /* transient admission estimate, not a geometry limit */
#define MULTI_GROUPS 4u
typedef struct {
    u32 cell,key,lx,ly;
    i32 x,y;
    u32 present,direction,tlo,thi,llo,lhi,group,replacement,stage;
} multi_cell;
typedef struct {
    u32 count,removed,association,material,groups,singletons;
    u32 group_size[MULTI_GROUPS],group_flag[MULTI_GROUPS];
    u32 width,height,area,hash_capacity,workspace_bytes;
    u32 world,keep,recreate_count,handed,replacement_id,replacement_material;
    i32 origin_x,origin_y;
    multi_cell *cells;
    u32 *grid,*queue,*pointer_map;
} multi_work;

/* Allocate only inside the existing owner window, before world mutation.
 * Hash entries are indices+1; unqualified vector values are never dereferenced. */
static u32 multi_allocate(u32 base,u32 bytes) {
    typedef u32 (__attribute__((cdecl)) *allocate)(u32);
    return ((allocate)word(base,0xb074f0))(bytes);
}
static u32 multi_pointer_slot(const multi_work *m,u32 p) {
    u32 mask=m->hash_capacity-1;
    u32 hash=(p>>2);
    u32 at;
    hash^=hash>>16;
    hash*=0x7feb352du;
    hash^=hash>>15;
    at=hash&mask;
    while(m->pointer_map[at] && m->cells[m->pointer_map[at]-1].cell!=p)
        at=(at+1)&mask;
    return at;
}
static u32 multi_pointer_index(const multi_work *m,u32 p) {
    return m->pointer_map[multi_pointer_slot(m,p)];
}
static int multi_fixtures(u32 base,u32 body) {
    u32 fixture=word(body,0xbc),n=word(body,0xc0),k;
    u32 checkpoint=fixture,period=1,span=0;
    /* Use the native linked-list count, not the old arbitrary 256 limit.
     * Bound traversal by positive signed count and detect cycles using only
     * pointers obtained from already checked fixture nodes. */
    if (!n || n>0x7fffffffu) return 0;
    for (k=0;k<n;++k) {
        u32 shape,proxy,count,vertices;
        if (!fixture || (fixture&3) || word(fixture,0xc)!=body) return 0;
        shape=word(fixture,0x10);
        if (!shape || (shape&3) || word(shape,0)!=base+0xc07ae0 || word(shape,8)!=2) return 0;
        vertices=word(shape,0x148);
        proxy=word(fixture,0x28); count=word(fixture,0x2c);
        if (vertices<3 || vertices>8 || !proxy || (proxy&3) || count>1 ||
            (count && (word(proxy,0x20)!=fixture || word(proxy,0x24) ||
             !proxy_tree_ready(word(body,0xb0),proxy)))) return 0;
        fixture=word(fixture,8);
        if(fixture && fixture==checkpoint) return 0;
        if(++span==period) {
            checkpoint=fixture;span=0;
            if(period<=0x40000000u) period*=2;
        }
    }
    return fixture==0;
}
static int multi_owner_kind(u32 base,const retirement_ticket *t,u32 type) {
    u32 w=t->world,p=t->physics,b=t->old_body;
    if (!b || !world_phase_ready(base,w) || word(w,0)!=base+0xc013bc ||
        word(w,0x530)!=p || !idle(w,p) || !world_contains_once(t) ||
        physical_membership(t)!=1 || listener_key(base,w,p,t)!=1 ||
        !vector_absent(word(w,0x578),word(w,0x57c),0x48,0x48000,b)) return 0;
    return word(b,8)==type &&
        word(b,0xb0)==p && !byte(b,0x119) && !word(b,0xc4) && !word(b,0xc8) &&
        multi_fixtures(base,b);
}
static int multi_owner(u32 base,const retirement_ticket *t,u32 material) {
    return multi_owner_kind(base,t,(i32)word(material,0x1a4)>0?0u:2u);
}
/* Exact coordinate and identity checks precede all cell reads. */
static int multi_capture(u32 base,const retirement_ticket *t,u32 source_id,multi_work *m) {
    u32 materials,material,assoc,begin,end,k,j,key,cell,zero_x=0,zero_y=0,visited=0,cap,bytes,max_x=0,max_y=0;
    retirement_ticket q=*t;
    if (!world_phase_ready(base,t->world) || word(t->world,0x5a0) ||
        current_cell(t)!=t->old_cell || !source_id || source_id>65535) return 0;
    materials=word(t->world,0x53c);
    if (!materials || source_id>=word(materials,0x24) || !word(materials,0x18)) return 0;
    material=word(materials,0x18)+source_id*0x290u;
    if (word(material,0x30)!=source_id || word(material,0x38)!=3 ||
        word(material,0x204) || byte(material,0x1af) || !multi_owner(base,t,material)) return 0;
    assoc=word(t->old_body,0x11c);
    if (!assoc || (assoc&3) || word(assoc,0)!=t->old_body || word(assoc,0x38)!=material) return 0;
    begin=word(assoc,4); end=word(assoc,8);
    if (!begin || (begin&3) || end<=begin || ((end-begin)&3) ||
        end-begin<8 || end-begin>0x7fffffffu || word(assoc,0xc)<end) return 0;
    m->count=(end-begin)/4; m->removed=m->count; m->association=assoc; m->material=material;
    /* Precheck all products before allocator calls. Reserve snapshot+queue+
     * a <=4*n pointer table; bound combined work by a process budget. */
    if(m->count> MULTI_BUDGET/(sizeof(multi_cell)+20u)) return 0;
    cap=1;
    while(cap<m->count*2u) cap*=2;
    bytes=m->count*(sizeof(multi_cell)+4u)+cap*4u;
    if(bytes>=MULTI_BUDGET) return 0;
    m->workspace_bytes=bytes;
    m->cells=(multi_cell *)multi_allocate(base,bytes);
    if(!m->cells) return 0;
    m->queue=(u32 *)(m->cells+m->count);
    m->pointer_map=m->queue+m->count;m->hash_capacity=cap;
    for(k=0;k<cap;++k) m->pointer_map[k]=0;
    for(k=0;k<m->count;++k) {m->cells[k].stage=0;m->cells[k].replacement=0;}
    for(k=0;k<m->count;++k) {
        multi_cell *v=&m->cells[k];
        u32 lx,ly;
        cell=word(begin,k*4);
        if (!cell || (cell&3) || word(cell,0)!=base+0xbf8a6c ||
            word(cell,0x18)!=t->old_body || word(cell,0x14)!=material ||
            word(cell,0x38)!=t->id_lo || word(cell,0x3c)!=t->id_hi) return 0;
        lx=word(cell,0x30); ly=word(cell,0x34);
        /* Native raw local indexing is signed; reserve room for padding.
         * The combined area budget below is tighter than this arithmetic guard. */
        if(lx>=0x7ffffffdu || ly>=0x7ffffffdu) return 0;
        zero_x|=lx==0; zero_y|=ly==0;
        if(lx>max_x) max_x=lx;
        if(ly>max_y) max_y=ly;
        v->cell=cell;v->lx=lx;v->ly=ly;
        key=multi_pointer_slot(m,cell);
        if(m->pointer_map[key]) return 0;
        m->pointer_map[key]=k+1;
        v->x=(i32)word(cell,0x48); v->y=(i32)word(cell,0x4c);
        q.x=v->x; q.y=v->y;
        if (v->x< -8388608 || v->x>8388607 || v->y< -8388608 || v->y>8388607 ||
            current_cell(&q)!=cell) return 0;
        if (cell==t->old_cell) {
            if (m->removed!=m->count || q.x!=t->x || q.y!=t->y) return 0;
            m->removed=k;
        }
    }
    /* Native 0x744210 allocates raw max+1 by max+1 (unpadded flag 0).
     * Its component matrices can be full-size, so account conservatively
     * for 4-byte pointers, masks and padding using 32 bytes per padded slot.
     * This is an admission estimate, not a measured peak native allocation.
     * Preserve anchoring and reject overflow/allocation failure before mutation. */
    if(m->removed==m->count || !zero_x || !zero_y) return 0;
    m->width=max_x+1;m->height=max_y+1;
    bytes=(MULTI_BUDGET-m->workspace_bytes)/32u;
    if(m->width+2u>bytes/(m->height+2u)) return 0;
    m->area=m->width*m->height;
    if(m->count>m->area) return 0;
    m->grid=(u32 *)multi_allocate(base,m->area*4u);
    if(!m->grid) return 0;
    for(k=0;k<m->area;++k) m->grid[k]=0;
    for(k=0;k<m->count;++k) {
        multi_cell *v=&m->cells[k];
        key=v->ly*m->width+v->lx;
        if(m->grid[key]) return 0;
        m->grid[key]=k+1;v->key=key;
    }
    m->grid[m->cells[m->removed].key]=0;
    m->groups=0;m->singletons=0;
    /* V35 counts singleton components before mutation. The directed native
     * classifier must consume exactly this many owner-scoped permits.
     * Cell +0x5c==4 selects native material replacement rather than a body. */
    for(key=0;key<m->area;++key) if(m->grid[key]) {
        u32 head=0,tail=0,g=m->groups,flag;
        if(g>=MULTI_GROUPS) return 0;
        k=m->grid[key]-1;
        flag=byte(m->cells[k].cell,0x5c);
        m->group_flag[g]=flag;
        m->cells[k].group=g;
        m->queue[tail++]=key;m->grid[key]=0;
        for(;head<tail;++head) {
            u32 at=m->queue[head],x=at%m->width,y=at/m->width;
            u32 neighbors[4];
            neighbors[0]=x?at-1:m->area;
            neighbors[1]=x+1<m->width?at+1:m->area;
            neighbors[2]=y?at-m->width:m->area;
            neighbors[3]=y+1<m->height?at+m->width:m->area;
            for(j=0;j<4;++j) if(neighbors[j]<m->area && m->grid[neighbors[j]]) {
                if(tail>=m->count-1) return 0;
                k=m->grid[neighbors[j]]-1;
                if(byte(m->cells[k].cell,0x5c)!=flag) return 0;
                m->cells[k].group=g;
                m->grid[neighbors[j]]=0;m->queue[tail++]=neighbors[j];
            }
        }
        if(!tail || visited>m->count-1-tail) return 0;
        if(tail==1) ++m->singletons;
        m->group_size[g]=tail;visited+=tail;++m->groups;
    }
    if(!m->groups || visited!=m->count-1) return 0;
    m->recreate_count=0;m->keep=0;m->handed=0;m->world=t->world;
    if(m->groups>1) {
        u32 mode4=0,expected=0,id,dest;
        for(k=0;k<m->groups;++k) {
            if(m->group_flag[k]==4) ++mode4;
            if(m->group_size[k]>m->group_size[m->keep]) m->keep=k;
        }
        if(mode4) {
            /* 0x91EF70 places the largest group first, ties keep the first
             * row-major component. Uniform mode 4 bypasses the later mode
             * 3/5 reordering. Only the remaining components are recreated. */
            if(mode4!=m->groups) return 0;
            id=word(material,0x1e8);
            if(!id || id>65535 || id>=word(materials,0x24)) return 0;
            dest=word(materials,0x18)+id*0x290u;
            if(word(dest,0x30)!=id || word(dest,0x38)!=1 ||
                byte(dest,0x8c) || word(dest,0x204)) return 0;
            m->replacement_material=dest;m->replacement_id=id;
            for(k=0;k<m->count;++k) {
                multi_cell *v=&m->cells[k];
                i32 ox,oy;
                if(k==m->removed || v->group==m->keep) continue;
                ox=v->x-(i32)v->lx;oy=v->y-(i32)v->ly;
                if(!expected) {m->origin_x=ox;m->origin_y=oy;expected=1;}
                else if(ox!=m->origin_x || oy!=m->origin_y) return 0;
                ++m->recreate_count;
            }
            if(m->recreate_count!=m->count-1-m->group_size[m->keep]) return 0;
        }
    }
    return 1;
}
/* The native replacement is mechanical, not a declared heat-induced
 * phase transition. Do not invent an enthalpy offset or phase energy.
 * Preserve the model's sensible state only with identical capacity;
 * active latent progress also requires identical directional rules. */
static int multi_recreate_profile(volatile u32 *s,const multi_work *m) {
    u32 from=word(m->material,0x30),to=m->replacement_id;
    volatile u32 *a=s+0x904000/4+from*2,*b=s+0x904000/4+to*2;
    thermal_double cap=load_double(a);
    return a[0]==b[0] && a[1]==b[1] && finite_double(cap) && cap.value>0 &&
        s[0x201000/4+from*4]==1 && s[0x201000/4+to*4]==1;
}
static int multi_recreate_state(volatile u32 *s,const multi_work *m,const multi_cell *v) {
    thermal_double temp,latent;
    u32 from=word(m->material,0x30),to=m->replacement_id,k,off;
    volatile u32 *a,*b;
    temp.words[0]=v->tlo;temp.words[1]=v->thi;
    latent.words[0]=v->llo;latent.words[1]=v->lhi;
    if(!valid_celsius(temp) || !finite_double(latent)) return 0;
    if(!v->direction) return !v->llo && !v->lhi;
    if(v->direction!=1 && v->direction!=0xffffffffu) return 0;
    off=v->direction==1?0:8;
    a=s+0x504000/4+from*16+off;b=s+0x504000/4+to*16+off;
    if(!a[0] || a[2]!=v->tlo || a[3]!=v->thi ||
        latent.value<=0 || latent.value>load_double(a+4).value ||
        !finite_double(load_double(a+4))) return 0;
    for(k=0;k<8;++k) if(a[k]!=b[k]) return 0;
    return 1;
}
static int multi_replacement_record(volatile u32 *s,const multi_cell *v) {
    u32 k,n=0;
    volatile u32 *r=bucket(s,v->replacement);
    if(!v->replacement) return 0;
    for(k=0;k<8;++k,r+=4) if(r[0]==v->replacement) {
        if(r[1]!=v->direction || r[2]!=v->tlo || r[3]!=v->thi ||
            r[0x303000/4]!=v->llo || r[0x303004/4]!=v->lhi) return 0;
        ++n;
    }
    return n==1;
}
/* Capture/check all records while locked. Explicitly materialize the old
 * default when a replacement receives a new identity. */
static int multi_heat(volatile u32 *s,multi_work *m,int capture,int after) {
    u32 i,k,n;
    volatile u32 *profile=s+0x201000/4+word(m->material,0x30)*4;
    if (!s[17] || (m->recreate_count && !multi_recreate_profile(s,m))) return 0;
    for(i=0;i<m->count;++i) {
        multi_cell *v=&m->cells[i];
        volatile u32 *r,*entry;
        int recreate;
        if (i==m->removed) continue;
        recreate=m->recreate_count && v->group!=m->keep;
        entry=bucket(s,v->cell); r=0;n=0;
        for(k=0;k<8;++k,entry+=4) if(entry[0]==v->cell) {r=entry;++n;}
        if(n>1) return 0;
        if(after && recreate) {
            if(n || v->stage!=2 || !multi_replacement_record(s,v) ||
                !multi_recreate_state(s,m,v)) return 0;
            continue;
        }
        if(capture) {
            v->present=n;
            if(r) {v->direction=r[1]; v->tlo=r[2];v->thi=r[3];
                v->llo=r[0x303000/4];v->lhi=r[0x303004/4];}
            else if(recreate) {
                if(profile[0]!=1) return 0;
                v->direction=0;v->llo=0;v->lhi=0;v->tlo=profile[2];v->thi=profile[3];
            }
        } else if(n!=v->present || (r && (r[1]!=v->direction || r[2]!=v->tlo ||
            r[3]!=v->thi || r[0x303000/4]!=v->llo || r[0x303004/4]!=v->lhi))) return 0;
        if(recreate) {
            if(!multi_recreate_state(s,m,v)) return 0;
            if(!r && (profile[0]!=1 || profile[2]!=v->tlo || profile[3]!=v->thi)) return 0;
            if(!capture && (v->stage!=1 || !multi_replacement_record(s,v))) return 0;
        }
    }
    return 1;
}
/* Construct the exact class-1 cells while every original is still alive.
 * The native allocator therefore cannot recycle any original identity.
 * Reserve the actual pointer-keyed records before any destructive call. */
static int multi_prepare_replacements(u32 base,volatile u32 *s,const retirement_ticket *t,multi_work *m) {
    typedef u32 (__attribute__((thiscall)) *factory)(u32,i32,i32,u32,u32);
    retirement_ticket q=*t;
    u32 i,k,p;
    if(!m->recreate_count) return 12;
    for(i=0;i<m->count;++i) {
        multi_cell *v=&m->cells[i];
        volatile u32 *r,*free_entry=0;
        if(i==m->removed || v->group==m->keep) continue;
        q.x=v->x;q.y=v->y;q.material=m->replacement_id;
        if(!world_phase_ready(base,t->world) || current_cell(&q)!=v->cell ||
            s[0x984008/4]) return 14;
        p=((factory)(base+0x3048c0))(t->world,v->x,v->y,m->replacement_material,0);
        if(!p) return s[0x984008/4]?14:5;
        q.liquid=p;
        if(multi_pointer_index(m,p) || !world_phase_ready(base,t->world) ||
            current_cell(&q)!=v->cell || !liquid_matches(base,&q)) return 14;
        v->replacement=p;v->stage=1;
        if(!try_lock(s)) return 14;
        if(s[0x984008/4] || !multi_recreate_profile(s,m) ||
            !multi_recreate_state(s,m,v)) {unlock(s);return 14;}
        r=bucket(s,p);
        for(k=0;k<8;++k,r+=4) {
            if(r[0]==p) {v->stage=0;unlock(s);return 14;}
            if(!r[0] && !free_entry) free_entry=r;
        }
        if(!free_entry) {unlock(s);return 5;}
        free_entry[2]=v->tlo;free_entry[3]=v->thi;
        free_entry[0x303000/4]=v->llo;free_entry[0x303004/4]=v->lhi;
        free_entry[1]=v->direction;free_entry[0]=p;
        unlock(s);
    }
    return 12;
}
/* Invoked only from the exact nested factory callsite by the native stub.
 * Native 0x71B140 retains responsibility for slot publication/notification.
 * A mismatch quarantines the operation; returning zero tells the stub to
 * execute the original factory instead of publishing a NULL object. */
u32 thermal_recreated_factory(u32 base,volatile u32 *s,u32 world,i32 x,i32 y,u32 material,u32 flag) {
    multi_work *m=(multi_work *)s[0x98401c/4];
    multi_cell *v;
    retirement_ticket q;
    i32 lx,ly;
    u32 index;
    if(!m || world!=m->world || flag || material!=m->replacement_material ||
        !world_phase_ready(base,world) || s[0x984008/4]) goto fail;
    lx=x-m->origin_x;ly=y-m->origin_y;
    if(lx<0 || ly<0 || (u32)lx>=m->width || (u32)ly>=m->height) goto fail;
    index=m->grid[(u32)ly*m->width+(u32)lx];
    if(!index || index>m->count) goto fail;
    v=&m->cells[index-1];
    if(index-1==m->removed || v->group==m->keep || v->x!=x || v->y!=y ||
        v->stage!=1 || !v->replacement) goto fail;
    q.world=world;q.x=x;q.y=y;q.material=m->replacement_id;q.liquid=v->replacement;
    if(!current_slot(&q) || current_cell(&q) || !liquid_matches(base,&q)) goto fail;
    if(!try_lock(s)) goto fail;
    if(!multi_replacement_record(s,v)) {unlock(s);goto fail;}
    unlock(s);
    v->stage=2;++m->handed;
    return v->replacement;
fail:
    s[0x984008/4]=1;
    return 0;
}
static int multi_release_replacements(volatile u32 *s,multi_work *m) {
    u32 i,p;
    int ok=1;
    if(!m->cells) return 1;
    for(i=0;i<m->count;++i) {
        multi_cell *v=&m->cells[i];
        if(v->stage!=1) continue;
        p=v->replacement;v->stage=0;
        discard_private(p);
        if(!record_absent(s,p)) ok=0;
    }
    return ok;
}
/* Recheck vector membership and each exact original world slot. No old
 * target is dereferenced after native fragmentation. */
static int multi_live(u32 base,const retirement_ticket *t,multi_work *m,int after) {
    u32 assoc,begin,end,k,key,n=m->count-(after?1u:0u);
    retirement_ticket q=*t;
    if (!multi_owner(base,t,m->material)) return 0;
    assoc=word(t->old_body,0x11c);
    if (assoc!=m->association || word(assoc,0)!=t->old_body || word(assoc,0x38)!=m->material) return 0;
    begin=word(assoc,4);end=word(assoc,8);
    if (!begin || (begin&3) || end<=begin || end-begin!=n*4 || word(assoc,0xc)<end) return 0;
    for(k=0;k<m->area;++k) m->grid[k]=0;
    for(k=0;k<m->count;++k) {
        multi_cell *v=&m->cells[k];
        if(after && k==m->removed) continue;
        q.x=v->x;q.y=v->y;
        if(current_cell(&q)!=v->cell || word(v->cell,0)!=base+0xbf8a6c ||
            word(v->cell,0x14)!=m->material || word(v->cell,0x18)!=t->old_body ||
            word(v->cell,0x38)!=t->id_lo || word(v->cell,0x3c)!=t->id_hi ||
            word(v->cell,0x48)!=(u32)v->x || word(v->cell,0x4c)!=(u32)v->y ||
            word(v->cell,0x30)!=v->lx || word(v->cell,0x34)!=v->ly) return 0;
        m->grid[v->key]=v->cell;
    }
    for(k=0;k<n;++k) {
        u32 c=word(begin,k*4),x,y;
        if(!c || (after && c==t->old_cell)) return 0;
        /* Lookup only the already qualified pointers, not unknown vector members. */
        key=multi_pointer_index(m,c);
        if(!key) return 0;
        --key;
        if(after && key==m->removed) return 0;
        x=m->cells[key].key;
        y=m->grid[x];
        if(y!=c) return 0;
        m->grid[x]=0;
    }
    return 1;
}

/* After native splitting, qualify each surviving cell by its exact world
 * slot before reading its new logical body identity. Every predicted group
 * must belong to a registered body or an explicitly prepared replacement.
 * Identity transfer is only via the exact native factory path. Local coordinates may be rebased
 * by the same translation throughout a component. */
static int multi_fragments_live(u32 base,const retirement_ticket *t,multi_work *m) {
    u32 bodies[MULTI_GROUPS],lo[MULTI_GROUPS],hi[MULTI_GROUPS],assoc[MULTI_GROUPS];
    i32 dx[MULTI_GROUPS],dy[MULTI_GROUPS];
    u32 i,j,g,b,n,begin,end,k,old=0;
    retirement_ticket q=*t;
    if(!world_phase_ready(base,t->world) || word(t->world,0x530)!=t->physics ||
        !idle(t->world,t->physics) || word(t->world,0x5a0)) return 0;
    for(g=0;g<m->groups;++g) bodies[g]=0;
    for(k=0;k<m->area;++k) m->grid[k]=0;
    for(i=0;i<m->count;++i) {
        multi_cell *v=&m->cells[i];
        u32 cell=v->cell,lx,ly,idlo,idhi;
        i32 x,y;
        if(i==m->removed) continue;
        g=v->group;
        q.x=v->x;q.y=v->y;
        if(g>=m->groups) return 0;
        if(m->recreate_count && g!=m->keep) {
            q.material=m->replacement_id;q.liquid=v->replacement;
            if(v->stage!=2 || !target_live(base,&q)) return 0;
            continue;
        }
        if(current_cell(&q)!=cell ||
            word(cell,0)!=base+0xbf8a6c || word(cell,0x14)!=m->material ||
            word(cell,0x48)!=(u32)v->x || word(cell,0x4c)!=(u32)v->y) return 0;
        b=word(cell,0x18);idlo=word(cell,0x38);idhi=word(cell,0x3c);
        lx=word(cell,0x30);ly=word(cell,0x34);
        if(!b || !(idlo|idhi) || (idlo==0xffffffffu && idhi==0xffffffffu) ||
            lx>m->width+1u || ly>m->height+1u) return 0;
        x=(i32)lx-(i32)v->lx;
        y=(i32)ly-(i32)v->ly;
        if(!bodies[g]) {
            for(j=0;j<m->groups;++j) if(bodies[j] &&
                (bodies[j]==b || (lo[j]==idlo && hi[j]==idhi))) return 0;
            q.old_body=b;q.id_lo=idlo;q.id_hi=idhi;
            if(m->recreate_count && b!=t->old_body) return 0;
            if(b==t->old_body) {
                if(idlo!=t->id_lo || idhi!=t->id_hi || !multi_owner(base,&q,m->material)) return 0;
                ++old;
            } else {
                /* 0x71DBD8 and 0x91F7BD choose static for cell+5c==1,
                 * dynamic otherwise. 0x71DDC3/CA updates owner and ID. */
                if(!multi_owner_kind(base,&q,m->group_flag[g]==1?0u:2u)) return 0;
            }
            assoc[g]=word(b,0x11c);
            if(!assoc[g] || (assoc[g]&3) || word(assoc[g],0)!=b ||
                word(assoc[g],0x38)!=m->material ||
                (b==t->old_body && assoc[g]!=m->association)) return 0;
            bodies[g]=b;lo[g]=idlo;hi[g]=idhi;dx[g]=x;dy[g]=y;
        } else if(bodies[g]!=b || lo[g]!=idlo || hi[g]!=idhi || dx[g]!=x || dy[g]!=y) return 0;
        m->grid[v->key]=cell;
    }
    if(old!=1) return 0;
    for(g=0;g<m->groups;++g) {
        if(m->recreate_count && g!=m->keep) continue;
        if(!bodies[g]) return 0;
        begin=word(assoc[g],4);end=word(assoc[g],8);
        n=m->group_size[g];
        if(!begin || (begin&3) || end<=begin || end-begin!=n*4 || word(assoc[g],0xc)<end) return 0;
        for(k=0;k<n;++k) {
            u32 cell=word(begin,k*4);
            i=multi_pointer_index(m,cell);
            if(!i) return 0;
            --i;
            if(i==m->removed || m->cells[i].group!=g ||
                m->grid[m->cells[i].key]!=cell) return 0;
            m->grid[m->cells[i].key]=0;
        }
    }
    return 1;
}

static int multi_transaction(u32 base,volatile u32 *s,retirement_ticket *t,u32 source_id,multi_work *m) {
    typedef u32 (__attribute__((thiscall)) *factory)(u32,i32,i32,u32,u32);
    typedef u8 (__attribute__((thiscall)) *insert_cell)(u32,i32,i32,u32,u32);
    typedef void (__attribute__((thiscall)) *fragment)(u32,u32,u32*);
    typedef u32* (__attribute__((thiscall)) *erase_node)(u32,u32*,u32);
    typedef void (__attribute__((thiscall)) *notify_cell)(u32,i32,i32,u32);
    fusion_snapshot before,after;
    thermal_double temp,again;
    u32 material,materials,object,k,node,iterator,removed,vec[3];
    volatile u32 *entry,*free_entry=0;
    int valid;
    if(s[0x98401c/4] || s[0x984018/4] || s[0x984014/4] || s[0x984010/4]) return 14;
    if(!multi_capture(base,t,source_id,m) || !word(t->world,0x5d0) ||
        !word(word(t->world,0x5d0),0x40)) return 5;
    materials=word(t->world,0x53c);
    if(t->material>=word(materials,0x24)) return 5;
    material=word(materials,0x18)+t->material*0x290u;
    if(word(material,0x30)!=t->material || word(material,0x38)!=s[37] ||
        (s[37]!=1 && s[37]!=2) || byte(material,0x8c)) return 5;
    if(!try_lock(s)) return 5;
    valid=fusion_proposal(s,t,source_id,&before,&temp) && multi_heat(s,m,1,0);
    unlock(s);
    if(!valid) return 5;
    valid=multi_prepare_replacements(base,s,t,m);
    if(valid!=12) return valid;
    object=((factory)(base+0x3048c0))(t->world,t->x,t->y,material,0);
    if(s[0x984008/4]) return 14;
    if(!object) return 5;
    if(object==t->old_cell || !world_phase_ready(base,t->world) || current_cell(t)==object) return 14;
    t->liquid=object;
    if(!liquid_matches(base,t) || !multi_live(base,t,m,0) || word(t->world,0x5a0)) return 14;
    if(!try_lock(s)) return 14;
    valid=fusion_proposal(s,t,source_id,&after,&again) && same_snapshot(&before,&after) &&
        temp.words[0]==again.words[0] && temp.words[1]==again.words[1] && multi_heat(s,m,0,0);
    if(valid) {
        entry=bucket(s,object);
        for(k=0;k<8;++k,entry+=4) {
            if(entry[0]==object) {unlock(s);return 14;}
            if(!entry[0] && !free_entry) free_entry=entry;
        }
    }
    if(!valid || !free_entry) {
        unlock(s); discard_private(object);t->liquid=0;
        return valid && record_absent(s,object)?5:14;
    }
    t->t_lo=temp.words[0];t->t_hi=temp.words[1];
    free_entry[2]=t->t_lo;free_entry[3]=t->t_hi;
    free_entry[0x303000/4]=0;free_entry[0x303004/4]=0;
    free_entry[1]=0;free_entry[0]=object;
    unlock(s);
    if(!multi_live(base,t,m,0) || word(t->world,0x5a0) ||
        thermal_live(s,t,0)!=1 || s[0x984008/4]) return 14;
    /* Ownership transfers at insertion, even if it rejects. */
    if(!((insert_cell)(base+0x31b080))(t->world,t->x,t->y,object,0)) {
        t->liquid=0;
        return multi_live(base,t,m,0) && record_absent(s,object)?5:14;
    }
    if(s[0x984008/4] || !target_live(base,t) || !pending_exact(t) ||
        !multi_owner(base,t,m->material) || thermal_live(s,t,0)!=1) return 14;
    /* Same sequence as 0x71D0C0: copy the one removed pointer, erase its
     * exact pending map node, invoke fragment directly, not the global drain.
     * 0x71E120 copies the input vector; it does not free our stack vector. */
    removed=t->old_cell;
    vec[0]=(u32)&removed;vec[1]=vec[0]+4;vec[2]=vec[1];
    node=word(word(t->world,0x59c),4);
    ((erase_node)(base+0x49d360))(t->world+0x59c,&iterator,node);
    if(word(t->world,0x5a0) || s[0x984008/4]) return 14;
    /* Authorize only the known synchronous internal transform call from
     * 0x71DC6C, once per additional component. No foreign producer bypass. */
    if(s[0x98401c/4] || s[0x984018/4] || s[0x984014/4] || s[0x984010/4]) return 14;
    if(m->recreate_count) {
        for(k=0;k<m->area;++k) m->grid[k]=0;
        for(k=0;k<m->count;++k)
            if(k!=m->removed && m->cells[k].group!=m->keep) m->grid[m->cells[k].key]=k+1;
        s[0x98401c/4]=(u32)m;
    }
    s[0x984014/4]=m->recreate_count?0:m->groups-1;
    s[0x984018/4]=m->singletons;
    ((fragment)(base+0x31e120))(t->world,t->old_body,vec);
    valid=!s[0x984018/4] && !s[0x984014/4] && !s[0x984010/4] &&
        m->handed==m->recreate_count;
    s[0x98401c/4]=0;
    s[0x984018/4]=0;
    s[0x984014/4]=0;
    if(!valid || s[0x984008/4] || word(t->world,0x5a0) ||
        !target_live(base,t) || !multi_fragments_live(base,t,m) ||
        thermal_live(s,t,1)!=1 || !try_lock(s)) return 14;
    valid=multi_heat(s,m,0,1);
    unlock(s);
    if(!valid) return 14;
    ((notify_cell)(base+0x318bb0))(t->world,t->x,t->y,1);
    if(s[0x984008/4] || !target_live(base,t) || !multi_fragments_live(base,t,m) ||
        thermal_live(s,t,1)!=1 || !try_lock(s)) return 14;
    valid=multi_heat(s,m,0,1);
    unlock(s);
    return valid?12:14;
}
static int thermal_multi_execute(u32 base,volatile u32 *s,retirement_ticket *t,u32 source_id) {
    typedef u32 (__attribute__((cdecl)) *allocate)(u32);
    typedef void (__attribute__((cdecl)) *release)(u32);
    multi_work *m;
    int status;
    if(!word(base,0xb074f0) || !word(base,0xb074f4)) return 5;
    m=(multi_work *)((allocate)word(base,0xb074f0))(sizeof(multi_work));
    if(!m) return 5;
    m->cells=0;m->grid=0;
    status=multi_transaction(base,s,t,source_id,m);
    if(!multi_release_replacements(s,m) || s[0x984008/4]) status=14;
    if(m->grid) ((release)word(base,0xb074f4))((u32)m->grid);
    if(m->cells) ((release)word(base,0xb074f4))((u32)m->cells);
    ((release)word(base,0xb074f4))((u32)m);
    return status;
}

/* V30 solidification: prepare a fresh 1x1 body without replacing the occupied
 * source slot. Native 0x71BD10(flag=0) constructs/registers the body and cell;
 * 0x71C22E..0x71C260 skips publication if the slot is occupied. The resulting
 * cell belongs to its association, not to a private ordinary-cell factory.
 * Only after all checks and thermal reservation do we remove the old liquid
 * through GridWorld's original removal method and publish the prepared cell.
 * The same exclusive owner window covers preparation, commit and rollback.
 */
static int freezing_world(u32 base,const retirement_ticket *t) {
    return world_phase_ready(base,t->world) &&
        word(t->world,0)==base+0xc013bc &&
        word(t->world,0x530)==t->physics &&
        idle(t->world,t->physics) && !word(t->world,0x5a0);
}
static u32 registered_material(u32 world,u32 id,u32 klass) {
    u32 materials,first,material;
    if (!id || id>65535) return 0;
    materials=word(world,0x53c);
    if (!materials || id>=word(materials,0x24)) return 0;
    first=word(materials,0x18);
    if (!first || first>0xffffffffu-id*0x290u-0x290u) return 0;
    material=first+id*0x290u;
    return word(material,0x30)==id && word(material,0x38)==klass?material:0;
}
static int freezing_source(u32 base,const retirement_ticket *t,u32 source_id) {
    u32 cell=t->old_cell;
    retirement_ticket q=*t;
    if (!freezing_world(base,t) || !cell || current_cell(t)!=cell) return 0;
    q.liquid=cell;q.material=source_id;
    if(!liquid_matches(base,&q)) return 0;
    return !word(word(cell,0x14),0x204);
}
static int unchanged_freeze(volatile u32 *s,const retirement_ticket *t,u32 source_id,
        const fusion_snapshot *before) {
    fusion_snapshot after;
    thermal_double temp;
    int valid;
    if (!try_lock(s)) return 0;
    valid=fusion_proposal(s,t,source_id,&after,&temp) && same_snapshot(before,&after);
    unlock(s);
    return valid;
}
/* Fresh native body: qualify membership before reading its association.
 * Body type 0/2 follows native material+0x1A4; no reinterpretation by name.
 * This verifies a one-cell polygon with no joints; it does not require
 * the solid to be already visible in the grid. */
static int prepared_solid(u32 base,retirement_ticket *b,u32 material) {
    u32 body=b->old_body,association,begin,end,cell,type;
    if (!body || (body&3) || !freezing_world(base,b) ||
        !world_contains_once(b)) return 0;
    b->id_lo=word(body,0x110); b->id_hi=word(body,0x114);
    if (!(b->id_lo|b->id_hi) ||
        (b->id_lo==0xffffffffu && b->id_hi==0xffffffffu) ||
        physical_membership(b)!=1 || listener_key(base,b->world,b->physics,b)!=1) return 0;
    type=(i32)word(material,0x1a4)>0?0u:2u;
    if (word(body,8)!=type || word(body,0xb0)!=b->physics || byte(body,0x119) ||
        word(body,0xc4) || word(body,0xc8) || word(body,0xc0)!=1 ||
        !fixture_polygon_ready(base,word(body,0xbc),body) ||
        !vector_absent(word(b->world,0x578),word(b->world,0x57c),0x48,0x48000,body)) return 0;
    association=word(body,0x11c);
    if (!association || (association&3) || word(association,0)!=body ||
        word(association,0x18)!=1 || word(association,0x38)!=material) return 0;
    begin=word(association,4); end=word(association,8);
    if (!begin || (begin&3) || end<=begin || end-begin!=4 ||
        word(association,0xc)<end) return 0;
    cell=word(begin,0);
    if (!cell || (cell&3) || (b->old_cell && cell!=b->old_cell) ||
        word(cell,0)!=base+0xbf8a6c || word(cell,0x14)!=material ||
        word(cell,0x18)!=body || word(cell,0x38)!=b->id_lo ||
        word(cell,0x3c)!=b->id_hi || word(cell,0x48)!=(u32)b->x ||
        word(cell,0x4c)!=(u32)b->y) return 0;
    b->old_cell=cell;
    return 1;
}
/* Roll back only the exact prepared body while the original liquid is live.
 * 0x71C780 uses 0x70D260, which clears a slot only if it still contains the
 * solid being removed. A detached prepared solid cannot clear the liquid.
 * On normal return verify world/physics/listener absence and thermal cleanup.
 */
static int rollback_solid(u32 base,volatile u32 *s,retirement_ticket *t,
        retirement_ticket *b,u32 source_id,u32 material,const fusion_snapshot *before) {
    typedef u8 (__attribute__((thiscall)) *remove_body)(u32,u32);
    if (!freezing_source(base,t,source_id) || !prepared_solid(base,b,material) ||
        b->old_cell==t->old_cell || s[0x984008/4]) return 14;
    if (!((remove_body)(base+0x31c780))(b->world,b->old_body) ||
        s[0x984008/4] || !freezing_source(base,t,source_id) ||
        !vector_absent(word(b->world,0x560),word(b->world,0x564),4,0x40000,b->old_body) ||
        physical_membership(b)!=0 || listener_key(base,b->world,b->physics,b)!=0 ||
        !record_absent(s,b->old_cell) || !unchanged_freeze(s,t,source_id,before)) return 14;
    t->liquid=0;
    return 5;
}
/* Native factory uses an 0x20-byte matrix object with a separately allocated
 * DWORD buffer. Reproduce 0x71B215..0x71B25E, except flag=0 to preserve liquid.
 * No call that can reenter lifecycle hooks takes place under the thermal lock.
 */
static int thermal_freeze_execute(u32 base,volatile u32 *s,retirement_ticket *t,u32 source_id) {
    typedef u32 (__attribute__((thiscall)) *matrix_init)(u32*,u32,u32);
    typedef u32 (__attribute__((thiscall)) *solid_factory)(u32,i32,i32,u32*,u32,u32,u32,u32,u32,u32);
    typedef void (__attribute__((cdecl)) *release_buffer)(u32);
    typedef void (__attribute__((thiscall)) *remove_cell)(u32,u32,i32,i32);
    typedef void (__attribute__((thiscall)) *notify_cell)(u32,i32,i32,u32);
    retirement_ticket b={0};
    fusion_snapshot before,after;
    thermal_double temp,again;
    u32 matrix[8],material,body,world=t->world,k,count,world_count,old_end;
    volatile u32 *entry,*free_entry=0,*slot;
    int valid;
    if (t->x< -8388608 || t->x>8388607 || t->y< -8388608 || t->y>8388607 ||
        !freezing_source(base,t,source_id) || !word(world,0x5d0) ||
        !word(word(world,0x5d0),0x40)) return 5;
    material=registered_material(world,t->material,3);
    if (!material || byte(material,0x8c) || !word(base,0xb074f4)) return 5;
    slot=current_slot(t);
    if (!slot || *slot!=t->old_cell || !try_lock(s)) return 5;
    valid=fusion_proposal(s,t,source_id,&before,&temp);
    unlock(s);
    if (!valid) return 5;
    count=word(t->physics,0x19234);
    world_count=word(world,0x560); old_end=word(world,0x564);
    if (count>=65536 || old_end<world_count || old_end-world_count>=0x40000 ||
        ((old_end-world_count)&3)) return 5;
    world_count=old_end-world_count;
    ((matrix_init)(base+0x49a5e0))(matrix,1,1);
    if (!matrix[6]) return 5;
    if (matrix[0]!=1 || matrix[1]!=1 || matrix[2]!=1 || matrix[7]!=1 ||
        !freezing_source(base,t,source_id) || current_slot(t)!=slot ||
        s[0x984008/4]) {
        ((release_buffer)word(base,0xb074f4))(matrix[6]);
        return 14;
    }
    *(u32 *)matrix[6]=1;
    body=((solid_factory)(base+0x31bd10))(world,t->x,t->y,matrix,t->material,0,0,0,0,0);
    ((release_buffer)word(base,0xb074f4))(matrix[6]);
    if (s[0x984008/4] || !freezing_source(base,t,source_id) ||
        current_slot(t)!=slot) return 14;
    if (!body) {
        if (word(t->physics,0x19234)!=count ||
            word(world,0x564)-word(world,0x560)!=world_count ||
            !unchanged_freeze(s,t,source_id,&before)) return 14;
        return 5;
    }
    b.world=world; b.physics=t->physics; b.old_body=body; b.x=t->x; b.y=t->y;
    if (!prepared_solid(base,&b,material) || b.old_cell==t->old_cell) return 14;
    if (!try_lock(s)) return rollback_solid(base,s,t,&b,source_id,material,&before);
    valid=fusion_proposal(s,t,source_id,&after,&again) && same_snapshot(&before,&after) &&
        again.words[0]==temp.words[0] && again.words[1]==temp.words[1];
    if (valid) {
        entry=bucket(s,b.old_cell);
        for(k=0;k<8;++k,entry+=4) {
            if (entry[0]==b.old_cell) {valid=0;break;}
            if (!entry[0] && !free_entry) free_entry=entry;
        }
    }
    if (!valid || !free_entry) {
        unlock(s);
        return rollback_solid(base,s,t,&b,source_id,material,&before);
    }
    t->liquid=b.old_cell; t->t_lo=temp.words[0]; t->t_hi=temp.words[1];
    free_entry[2]=t->t_lo; free_entry[3]=t->t_hi;
    free_entry[0x303000/4]=0; free_entry[0x303004/4]=0;
    free_entry[1]=0; free_entry[0]=b.old_cell;
    unlock(s);
    /* Last reversible boundary. Roll back without touching liquid on refusal. */
    if (!freezing_source(base,t,source_id) || !prepared_solid(base,&b,material) ||
        current_slot(t)!=slot || !unchanged_freeze(s,t,source_id,&before) ||
        thermal_live(s,t,0)!=1 || s[0x984008/4])
        return rollback_solid(base,s,t,&b,source_id,material,&before);
    /* The native liquid-removal routine clears this exact slot and destroys
     * its ordinary cell. 0x71C27F originally publishes the associated solid
     * with a DWORD store; reproduce only that final store in the same slot.
     * Do not pass a registered solid to ordinary 0x71B080's failure destructor.
     */
    ((remove_cell)(base+0x31b400))(world,t->old_cell,t->x,t->y);
    if (!freezing_world(base,t) || current_slot(t)!=slot) return 14;
    if (*slot==t->old_cell)
        return rollback_solid(base,s,t,&b,source_id,material,&before);
    if (*slot || !prepared_solid(base,&b,material) ||
        thermal_live(s,t,1)!=1) return 14;
    *slot=b.old_cell;
    if (s[0x984008/4]) return 14;
    ((notify_cell)(base+0x318bb0))(world,t->x,t->y,1);
    return !s[0x984008/4] && freezing_world(base,t) &&
        current_cell(t)==b.old_cell && prepared_solid(base,&b,material) &&
        thermal_live(s,t,1)==1?12:14;
}

/* Terminal delivery for the future private, explicit mode-6 dispatcher.
 * The dispatcher must own the SAME mailbox request from admission through
 * delivery (no concurrent poll/cancel/reset/submit or recursive dispatcher).
 * This is not a world lease or request generation check. Never dereference
 * world/cell pointers here: lifecycle invalidation may have cleared +152.
 * 1 delivered, 0 mismatch/invalid, -2 side lock busy. A delivery failure
 * after execution is uncertain; the caller must contain it, never replay.
 * V27 has no caller for this entry and never publishes mode 6.
 */
int thermal_solid_publish_result(volatile u32 *s,const retirement_ticket *t,u32 source_id,int status) {
    thermal_double temp;
    int cooling;
    if (!s || !t || !t->world || !t->old_cell || !source_id || source_id>65535 ||
        !t->material || t->material>65535 || source_id==t->material ||
        (status!=5 && status!=12 && status!=14)) return 0;
    if (status==12) {
        temp.words[0]=t->t_lo; temp.words[1]=t->t_hi;
        if (!t->liquid || t->liquid==t->old_cell || !valid_celsius(temp)) return 0;
    }
    if (!try_lock(s)) return -2;
    cooling=solid_cooling(s);
    if (!s[17] || s[18]!=1 || s[19]!=9 || s[0x458/4]!=6 || s[0x468/4]!=t->world ||
        s[20]!=(u32)t->x || s[21]!=(u32)t->y || s[24]!=1 || s[25]!=1 || s[26]!=1 ||
        (s[30]!=0 && s[30]!=4) ||
        (!cooling && !solid_heating(s)) || s[49]!=t->material ||
        s[50]!=source_id || s[51]!=source_id || s[58]!=(cooling?0xffffffffu:1u) ||
        (s[38] && s[38]!=t->old_cell) || (status==5 && s[38]!=t->old_cell) ||
        (status==12 && s[38])) {
        unlock(s);
        return 0;
    }
    if (status==12) {
        s[22]=t->t_lo; s[23]=t->t_hi;
        s[56]=0; s[57]=0; s[58]=0;
        ++s[27];
    } else if (status==5) {
        ++s[29];
        if (s[30]==4) {s[31]=5;status=15;}
    }
    s[38]=0; s[0x458/4]=0; s[0x468/4]=0; s[26]=0;
    s[18]=(u32)status; /* Publish terminal state last, under the side lock. */
    unlock(s);
    return 1;
}

/* Private dispatcher, deliberately unreachable from V27.
 * gate is a separate, aligned, process-session-owned DWORD: 0 ready, 1 busy,
 * 2 permanently quarantined. It must not alias the mailbox, ticket or world.
 * The future caller MUST establish the exclusive engine owner window and
 * exclusive mailbox lifetime, and prohibit cancellation/reset/submission
 * during this call. The gate only prevents dispatcher reentry, not Noita
 * mutations. Never initialize/reset it while a call is active or after 14.
 * Returns 0 no matching admission, -2 busy before admission, 5/12 delivered,
 * 14 quarantined (delivery may have failed). A 14 return is authoritative
 * even if the mailbox still says pending; caller must suspend the session.
 */
static int dispatch_core(u32 base,volatile u32 *s,u32 world,volatile u32 *gate)
    __asm__("sc_fusion_dispatch_core") __attribute__((used,noinline));

static int dispatch_core(u32 base,volatile u32 *s,u32 world,volatile u32 *gate) {
    retirement_ticket t;
    u32 expected=0,source_id,cell,source_class,dest_class;
    int status=5,delivered,cooling;
    if (!base || !s || !world || !gate || ((u32)gate&3)) return 0;
    if (!__atomic_compare_exchange_n(gate,&expected,1,0,__ATOMIC_ACQUIRE,__ATOMIC_RELAXED))
        return expected==1?-2:14;
    if (!try_lock(s)) {
        __atomic_store_n(gate,0,__ATOMIC_RELEASE);
        return -2;
    }
    if (s[17] && s[18]==1 && s[19]==9 && s[0x458/4]==6 &&
        s[0x468/4]==world && !s[38]) {
        s[0x458/4]=0; s[0x468/4]=0; s[26]=0; ++s[29];
        if (s[30]==4) {s[31]=11;s[18]=15;} else s[18]=11;
        unlock(s);
        __atomic_store_n(gate,0,__ATOMIC_RELEASE);
        return 11;
    }
    cooling=solid_cooling(s);
    if (!s[17] || s[18]!=1 || s[19]!=9 || s[0x458/4]!=6 ||
        s[0x468/4]!=world || s[24]!=1 || s[25]!=1 || s[26]!=1 ||
        (s[30]!=0 && s[30]!=4) ||
        (!cooling && !solid_heating(s)) || !s[38] || !s[49] || s[49]>65535 ||
        !s[50] || s[50]>65535 || s[49]==s[50] || s[50]!=s[51] ||
        s[58]!=(cooling?0xffffffffu:1u)) {
        unlock(s);
        __atomic_store_n(gate,0,__ATOMIC_RELEASE);
        return 0;
    }
    t.world=world; t.x=(i32)s[20]; t.y=(i32)s[21];
    t.old_cell=s[38]; t.material=s[49]; source_id=s[50];
    source_class=s[36];dest_class=s[37];
    unlock(s);
    /* R2: postpone before touching native objects while observed streaming
     * or deferred destruction is pending. These are volatile observations,
     * not a lease: producers may start after this check. The external
     * exclusive owner window remains mandatory. Do not consume the mailbox
     * or publish rejection merely because streaming is temporarily busy. */
    if (*(const volatile u32 *)(base+0xe0800c) ||
        *(const volatile u32 *)(base+0xe07004) ||
        *(const volatile u32 *)(base+0xe08458)) {
        __atomic_store_n(gate,0,__ATOMIC_RELEASE);
        return -2;
    }
    t.physics=0; t.old_body=0; t.id_lo=0; t.id_hi=0;
    t.liquid=0; t.t_lo=0; t.t_hi=0;
    /* Read only the current slot, never dereference the retained candidate
     * until the slot and class match. Body pointer is qualified by execute's
     * live world/physics membership checks before direct dereference. */
    if (world_phase_ready(base,world) && word(world,0)==base+0xc013bc) {
        t.physics=word(world,0x530);
        if (t.physics && idle(world,t.physics) && !word(world,0x5a0) &&
            registered_material(world,source_id,source_class) &&
            registered_material(world,t.material,dest_class)) {
            cell=current_cell(&t);
            if (cooling) {
                status=thermal_freeze_execute(base,s,&t,source_id);
            } else if (cell && cell==t.old_cell && word(cell,0)==base+0xbf8a6c &&
                word(cell,0x48)==(u32)t.x && word(cell,0x4c)==(u32)t.y) {
                t.old_body=word(cell,0x18);
                t.id_lo=word(cell,0x38); t.id_hi=word(cell,0x3c);
                if (source_ready(base,&t,source_id))
                    status=thermal_solid_execute(base,s,&t,source_id);
                else
                    status=thermal_multi_execute(base,s,&t,source_id);
            }
        }
    }
    delivered=thermal_solid_publish_result(s,&t,source_id,status);
    if (status==14 || delivered!=1) {
        __atomic_store_n(gate,2,__ATOMIC_RELEASE);
        return 14;
    }
    __atomic_store_n(gate,0,__ATOMIC_RELEASE);
    return status;
}

/* cdecl wrapper: preserve x87/MMX/XMM/MXCSR across normal return. Align
 * FXSAVE area and outgoing stack, set masked default FP for core. No new
 * hook, no runtime mailbox offset, no exception recovery. Caller must save
 * flags and volatile GPRs if entering from a detour; DF must be clear. */
int thermal_solid_dispatch(u32 base,volatile u32 *storage,u32 world,volatile u32 *gate);
__asm__(
    ".text\n"
    ".p2align 4\n"
    ".globl thermal_solid_dispatch\n"
    ".type thermal_solid_dispatch,@function\n"
    "thermal_solid_dispatch:\n"
    "pushl %ebp\n"
    "movl %esp,%ebp\n"
    "andl $-16,%esp\n"
    "subl $528,%esp\n"
    "fxsave (%esp)\n"
    "fninit\n"
    "movl $0x1f80,512(%esp)\n"
    "ldmxcsr 512(%esp)\n"
    "pushl 20(%ebp)\n"
    "pushl 16(%ebp)\n"
    "pushl 12(%ebp)\n"
    "pushl 8(%ebp)\n"
    "call sc_fusion_dispatch_core\n"
    "addl $16,%esp\n"
    "fxrstor (%esp)\n"
    "movl %ebp,%esp\n"
    "popl %ebp\n"
    "ret\n"
    ".size thermal_solid_dispatch,.-thermal_solid_dispatch\n"
);

/* Private solidification postcondition (block 4.1). Read only, no engine
 * calls, no thermal writes. The caller must already own the same exclusive
 * world window across factory and verification and must pass the fresh body
 * result from that one invocation. A nonzero result is a candidate for
 * thermal transfer, not a committed conversion. Zero after any possible
 * publication means uncertain, never automatic retry or reversible rejection.
 * No retained pointers may be used after leaving this window. */
u32 thermal_solid_created_cell(u32 base,u32 world,u32 physics,u32 body,
                              u32 previous_liquid,i32 x,i32 y,u32 destination_id) {
    retirement_ticket t={0};
    u32 cell,association;
    if (!base || !world || !physics || !body || (body&3) ||
        !previous_liquid || (previous_liquid&3) ||
        !destination_id || destination_id>65535 ||
        !world_phase_ready(base,world) || word(world,0)!=base+0xc013bc ||
        word(world,0x530)!=physics || !idle(world,physics) || word(world,0x5a0)) return 0;
    t.world=world; t.physics=physics; t.old_body=body; t.x=x; t.y=y;
    cell=current_cell(&t);
    /* Only read the new identity from the current grid, never the former liquid. */
    if (!cell || (cell&3) || cell==previous_liquid ||
        word(cell,0)!=base+0xbf8a6c || word(cell,0x18)!=body ||
        word(cell,0x48)!=(u32)x || word(cell,0x4c)!=(u32)y) return 0;
    t.old_cell=cell; t.id_lo=word(cell,0x38); t.id_hi=word(cell,0x3c);
    if (!(t.id_lo|t.id_hi) || (t.id_lo==0xffffffffu && t.id_hi==0xffffffffu) ||
        !source_ready(base,&t,destination_id)) return 0;
    /* source_ready established exact world/physics membership and ownership
     * of this single cell. Only now read the body association directly. */
    association=word(body,0x11c);
    if (!association || word(association,0x18)!=1 ||
        word(association,0x38)!=word(cell,0x14) ||
        !world_phase_ready(base,world) || word(world,0x530)!=physics ||
        !idle(world,physics) || word(world,0x5a0) || current_cell(&t)!=cell) return 0;
    return cell;
}

/* Private common admission domain. No caller or native producer is installed.
 * One aligned process-lifetime DWORD, initially zero, distinct from the
 * thermal mailbox gate and resettable storage. Only these operations may
 * write it. Low 31 bits count admitted external producer scopes (including
 * outstanding child work); high bit alone denotes exclusive fusion.
 * A producer must acquire BEFORE capturing native references and retain
 * admission until its last child completes. A busy result never authorizes
 * dropping vanilla work; callers need a separately verified safe admission
 * boundary. Internal synchronous callees of the exclusive owner are NOT
 * external producer entries. This primitive does not prove hook coverage.
 */
int thermal_solid_domain_enter(volatile u32 *domain) {
    u32 seen,k;
    if (!domain || ((u32)domain&3)) return -1;
    for (k=0;k<16;++k) {
        seen=__atomic_load_n(domain,__ATOMIC_ACQUIRE);
        if (seen&0x80000000u) return seen==0x80000000u?0:-1;
        if (seen==0x7fffffffu) return -1;
        if (__atomic_compare_exchange_n(domain,&seen,seen+1,0,
                __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return 1;
    }
    return 0;
}

/* Call exactly once for each successful enter, after native work completes.
 * No bounded retry here: an admitted producer cannot abandon its release.
 * This is a count, not a per-thread token; caller proves balanced ownership.
 */
int thermal_solid_domain_leave(volatile u32 *domain) {
    u32 seen;
    if (!domain || ((u32)domain&3)) return -1;
    for (;;) {
        seen=__atomic_load_n(domain,__ATOMIC_ACQUIRE);
        if (!seen || (seen&0x80000000u)) return -1;
        if (__atomic_compare_exchange_n(domain,&seen,seen-1,0,
                __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return 1;
    }
}

/* Future installation must use this entry rather than the unguarded private
 * dispatcher. Coverage of R1/R2, native ownership and mailbox lifetime
 * remain external prerequisites. Acquire exclusive admission before any
 * world reads. Busy does not consume the request. Release on every normal
 * return, including mailbox quarantine, to avoid disabling vanilla work.
 * Caller supplies live disjoint domain/gate/storage and an audited ABI.
 */
int thermal_solid_domain_dispatch(u32 base,volatile u32 *storage,u32 world,
        volatile u32 *gate,volatile u32 *domain) {
    u32 expected=0;
    int status;
    if (!base || !world || !storage || !gate || !domain ||
        ((u32)storage&3) || ((u32)gate&3) || ((u32)domain&3) ||
        domain==gate || domain==storage || gate==storage) return 0;
    if (!__atomic_compare_exchange_n(domain,&expected,0x80000000u,0,
            __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return -2;
    status=thermal_solid_dispatch(base,storage,world,gate);
    expected=0x80000000u;
    /* Failure means a broken admission contract; never overwrite a count
     * or retry the conversion. The caller must suspend on status 14. */
    if (!__atomic_compare_exchange_n(domain,&expected,0,0,
            __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return 14;
    return status;
}

/* Private R2 scheduler handoff. These adapters are NOT installed.
 * The parent producer must already own a counted domain scope, acquired
 * before touching engine objects. Reserve a distinct scope before enqueue;
 * a worker may finish before the submission call returns. Parent and child
 * releases are independent. No waiting for fusion from inside a producer.
 */
static int domain_retain_child(volatile u32 *domain) {
    u32 seen;
    if (!domain || ((u32)domain&3)) return 0;
    for (;;) {
        seen=__atomic_load_n(domain,__ATOMIC_ACQUIRE);
        if (!seen || seen>=0x7fffffffu) return 0;
        if (__atomic_compare_exchange_n(domain,&seen,seen+1,0,
                __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return 1;
    }
}

/* Verified callback classes and original thunk RVAs in the reference PE.
 * Caller guarantees callable lifetime and exact build. Do not follow an
 * arbitrary virtual pointer. A future installation must pair all relevant
 * enqueue sites with completion sites, and must not change original thunks.
 */
static u32 stream_job_thunk(u32 base,u32 object) {
    u32 vt;
    if (!base || !object || (object&3)) return 0;
    vt=word(object,0);
    if (vt==base+0xbfe8a4) return base+0x5a5110; /* DeleteCellsJob */
    if (vt==base+0xbe82dc) return base+0x5a5350; /* retired descriptor writer */
    if (vt==base+0xbf61b8) return base+0x5a6120; /* world+0x544 job */
    if (vt==base+0xbfe57c) return base+0x5a4f50; /* descriptor preparation */
    return 0;
}

/* Original 0x84C1A0 thiscall: ECX scheduler, one stack argument, RET 4.
 * The source callable holder has its object pointer at +0x10.
 * Zero before admission means unsupported; never treat it as permission to
 * drop native work. A zero native result after admission is uncertain:
 * keep the child scope rather than risk premature fusion or double release.
 * Exceptional exits also retain admission. No retry after native enqueue.
 */
u32 thermal_solid_domain_submit_stream_job(u32 base,volatile u32 *domain,
        u32 scheduler,u32 holder) {
    typedef u32 (__attribute__((thiscall)) *submit_job)(u32,u32);
    u32 object,thunk,expected_scheduler;
    if (!base || !domain || ((u32)domain&3) || !scheduler ||
        !holder || (holder&3)) return 0;
    object=word(holder,0x10);
    thunk=stream_job_thunk(base,object);
    if (!thunk) return 0;
    expected_scheduler=word(base,thunk==base+0x5a6120?0xe051c0:0xe051c4);
    if (scheduler!=expected_scheduler || !domain_retain_child(domain)) return 0;
    return ((submit_job)(base+0x44c1a0))(scheduler,holder);
}

/* Private adapter for the matching callback's virtual +8 dispatch.
 * Original thunk receives ECX=callable, no stack arguments; scheduler
 * ignores its return. The caller must prove this is exactly one callback
 * of a previously admitted job, not an old/untracked job or a direct call.
 * Call the original thunk once, then release the child's scope on normal
 * return. The parent's independent scope may still be held.
 * No exception recovery, no arbitrary fallback, no vtable patch here.
 * Return -1 if contract invalid; integration cannot silently omit work.
 */
int thermal_solid_domain_complete_stream_job(u32 base,volatile u32 *domain,
        u32 object) {
    typedef void (__attribute__((thiscall)) *run_job)(u32);
    u32 thunk,seen;
    if (!domain || ((u32)domain&3)) return -1;
    seen=__atomic_load_n(domain,__ATOMIC_ACQUIRE);
    if (!seen || (seen&0x80000000u)) return -1;
    thunk=stream_job_thunk(base,object);
    if (!thunk) return -1;
    ((run_job)thunk)(object);
    return thermal_solid_domain_leave(domain);
}

/* V28: real common admission is provided by the runtime's native scope
 * detours. Under exclusive admission no new root or child can be published
 * through either scheduler. Their native per-slot counters cover already
 * queued work, including children and jobs with no externally retained handle.
 * No wait for a job while holding the exclusive domain. */
static int runtime_scheduler_idle(u32 base) {
    u32 k,j,scheduler,slots,cap;
    for (k=0;k<2;++k) {
        scheduler=word(base,0xe051c0+4*k);
        if (!scheduler || (scheduler&3)) return 0;
        slots=word(scheduler,0xc); cap=word(scheduler,0x14);
        if (cap!=8192 || !slots || (slots&3) ||
            slots>0xffffffffu-cap*0x28u) return 0;
        for(j=0;j<cap;++j)
            if (__atomic_load_n((volatile u32 *)(slots+j*0x28u+0x1c),
                    __ATOMIC_ACQUIRE)) return 0;
    }
    return 1;
}

/* Runtime page at the original end of thermal storage. Not reset with world
 * tables. [0] domain, [1] mailbox quarantine, [2] domain fault, [3] owner TID,
 * [4] unexpected synchronous reentry depth. Windows x86 TEB thread ID.
 * The native scope hooks use the same page. */
int thermal_solid_runtime_dispatch(u32 base,volatile u32 *storage,u32 world) {
    volatile u32 *p=storage+0x984000/4;
    u32 expected=0,tid;
    int result=-2;
    if (!base || !storage || !world || ((u32)storage&3)) return 0;
    if (__atomic_load_n(p+2,__ATOMIC_ACQUIRE) ||
        __atomic_load_n(p+1,__ATOMIC_ACQUIRE)==2) return 14;
    if (!__atomic_compare_exchange_n(p,&expected,0x80000000u,0,
            __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return -2;
    __asm__ volatile("movl %%fs:0x24,%0":"=r"(tid));
    __atomic_store_n(p+3,tid,__ATOMIC_RELEASE);
    if (!p[4] && !p[2] && runtime_scheduler_idle(base))
        result=thermal_solid_dispatch(base,storage,world,p+1);
    if (p[2] || p[4] || result==14) {
        __atomic_store_n(p+1,2,__ATOMIC_RELEASE);
        result=14;
    }
    __atomic_store_n(p+3,0,__ATOMIC_RELEASE);
    expected=0x80000000u;
    if (!__atomic_compare_exchange_n(p,&expected,0,0,
            __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) {
        __atomic_store_n(p+2,1,__ATOMIC_RELEASE);
        __atomic_store_n(p+1,2,__ATOMIC_RELEASE);
        return 14;
    }
    return result;
}

/* V31: expire only a deferred 1->3 or 3->1 ticket that has not begun
 * mutation. Share the exact gate with dispatch_core, then acquire the side
 * lock. Never clear a live transaction or an uncertain/terminal result.
 * 1 = terminal rejection published, 0 = no matching idle deferred ticket.
 * A charged pair retains its already transferred energy and status 15.
 * No world reads, calls, waits, re-enqueue or retries here. */
int fusion_expire_freeze(volatile u32 *s) {
    volatile u32 *p;
    u32 expected=0;
    int result=0;
    if (!s || ((u32)s&3)) return 0;
    p=s+0x984000/4;
    if (__atomic_load_n(p+2,__ATOMIC_ACQUIRE)) return 0;
    if (!__atomic_compare_exchange_n(p+1,&expected,1,0,
            __ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE)) return 0;
    if (try_lock(s)) {
        if (s[17] && s[18]==1 && s[19]==9 &&
            s[0x458/4]==6 && s[0x468/4] &&
            s[24]==1 && s[25]==1 && s[26]==1 &&
            (s[30]==0 || s[30]==4) &&
            ((solid_cooling(s) && s[58]==0xffffffffu) ||
             (solid_heating(s) && s[58]==1)) &&
            !__atomic_load_n(p+2,__ATOMIC_ACQUIRE)) {
            s[38]=0; s[0x458/4]=0; s[0x468/4]=0; s[26]=0;
            ++s[29];
            if (s[30]==4) {
                s[31]=5;
                s[18]=15;
            } else {
                s[18]=5;
            }
            result=1;
        }
        unlock(s);
    }
    __atomic_store_n(p+1,0,__ATOMIC_RELEASE);
    return result;
}
