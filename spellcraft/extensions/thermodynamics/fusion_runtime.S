.intel_syntax noprefix
.code32
.text
# V28 runtime relocation markers, resolved by fusion_runtime.lua.
.equ DOMAIN,0xa1b20001
.equ GATE,0xa1b20002
.equ FAULT,0xa1b20003
.equ STORAGE,0xa1b20004
.equ BASE,0xa1b20005
.equ PCALL,0xa1b20006
.equ OWNER,0xa1b20007
.equ NEST,0xa1b20008
.equ STATE,0xa1b20009
.equ DELETE_HANDLE,0xa1b2000a
.equ CROSS_CONT,0xa1b2000b
.equ VISIT_RELEASE,0xa1b2000c
.equ SOLID_CONT,0xa1b2000d
.equ UNSUPPORTED,0xa1b2000e
.equ WORLD_CONT,0xa1b2000f

# All integer state and EFLAGS restored. No calls into allocator, scheduler or
# Lua from admission. A producer only waits while a fusion owns the domain.
# Unexpected same-thread reentry must not deadlock the native game: quarantine
# fusion, allow original operation, and balance the nested scope separately.
scope_enter:
 pushfd
 pushad
 mov edx,DOMAIN
1:
 mov eax,[edx]
 test eax,eax
 jns 3f
 mov ecx,fs:[0x24]
 cmp ecx,[OWNER]
 jne 2f
 inc dword ptr [NEST]
 # V34: only the original direct CALL 0x71DC6C may enter under
 # the same owner while the fragment transaction grants a counted permit.
 # Stack: pushad+pushfd+scope return = 40 bytes to original caller.
 cmp dword ptr [NEST],1
 jne 6f
 mov ecx,BASE
 add ecx,0x31dc71
 cmp [esp+40],ecx
 jne 6f
 mov ecx,STORAGE
 cmp dword ptr [ecx+0x984014],0
 je 6f
 dec dword ptr [ecx+0x984014]
 jmp 5f
6:
 mov dword ptr [FAULT],1
 jmp 5f
2:
 pause
 jmp 1b
3:
 cmp dword ptr [FAULT],0
 jne 5f
 cmp eax,0x7fffffff
 je 4f
 lea ecx,[eax+1]
 lock cmpxchg [edx],ecx
 jne 1b
 jmp 5f
4:
 mov dword ptr [FAULT],1
5:
 popad
 popfd
 ret

# V35: keep a predicted singleton only inside the directed EXT-003
# fragmentation transaction. Preserve the original compare flags and GPRs.
# 0x91F07E replaces CMP EAX,1; JLE 0x91F0E7, exactly five bytes.
singleton_classify:
 cmp eax,1
 jl singleton_drop
 jg singleton_keep
 pushfd
 pushad
 mov edx,BASE
 lea ecx,[edx+0x31d525]
 cmp [ebp+4],ecx
 jne singleton_reject
 mov edx,DOMAIN
 cmp dword ptr [edx],0x80000000
 jne singleton_reject
 mov ecx,fs:[0x24]
 cmp ecx,[OWNER]
 jne singleton_reject
 cmp dword ptr [NEST],0
 jne singleton_reject
 cmp dword ptr [FAULT],0
 jne singleton_reject
 mov ecx,STORAGE
 cmp dword ptr [ecx+0x984018],0
 je singleton_reject
 dec dword ptr [ecx+0x984018]
 popad
 popfd
 jmp singleton_keep
singleton_reject:
 popad
 popfd
singleton_drop:
 push eax
 mov eax,BASE
 lea eax,[eax+0x51f0e7]
 xchg eax,[esp]
 ret
singleton_keep:
 push eax
 mov eax,BASE
 lea eax,[eax+0x51f083]
 xchg eax,[esp]
 ret


# V37: intercept only the verified native factory CALL within the mode-4
# replacement chain. Outside the transaction replay original CALL semantics.
# At entry ESP points to four original thiscall stack args.
recreated_factory_call:
 pushfd
 pushad
 mov edx,STORAGE
 cmp dword ptr [edx+0x98401c],0
 je recreated_original
 mov edx,DOMAIN
 cmp dword ptr [edx],0x80000000
 jne recreated_original
 mov ecx,fs:[0x24]
 cmp ecx,[OWNER]
 jne recreated_original
 cmp dword ptr [NEST],0
 jne recreated_original
 mov edx,BASE
 lea ecx,[edx+0x31b302]
 cmp [ebp+4],ecx
 jne recreated_original
 mov eax,[ebp]
 lea ecx,[edx+0x31b7df]
 cmp [eax+4],ecx
 jne recreated_original
 mov eax,[eax]
 lea ecx,[edx+0x31dbb0]
 cmp [eax+4],ecx
 jne recreated_original
 mov edi,esp
 and esp,-16
 sub esp,512
 fxsave [esp]
 sub esp,4
 push dword ptr [edi+48]
 push dword ptr [edi+44]
 push dword ptr [edi+40]
 push dword ptr [edi+36]
 push dword ptr [edi+24]
 push STORAGE
 push BASE
 cld
 call thermal_recreated_factory
 add esp,32
 fxrstor [esp]
 mov esp,edi
 test eax,eax
 jz recreated_original
 mov [edi+28],eax
 popad
 popfd
 lea esp,[esp+16]
 push eax
 mov eax,BASE
 lea eax,[eax+0x31b292]
 xchg eax,[esp]
 ret
recreated_original:
 popad
 popfd
 push eax
 mov eax,BASE
 lea eax,[eax+0x31b292]
 xchg eax,[esp]
 push eax
 mov eax,BASE
 lea eax,[eax+0x3048c0]
 xchg eax,[esp]
 ret


# V41: image capture, serialization, read, restoration and destructor.
# Every wrapper preserves integer state, flags and floating-point environment.
.macro persist_enter
 pushfd
 pushad
 mov edi,esp
 and esp,-16
 sub esp,512
 fxsave [esp]
 cld
.endm
.macro persist_exit bytes
 add esp,\bytes
 fxrstor [esp]
 mov esp,edi
 popad
 popfd
.endm
.macro persist_jump rva
 push eax
 mov eax,BASE
 lea eax,[eax+\rva]
 xchg eax,[esp]
 ret
.endm
# V42: retain exact per-body thermal state through the native image.
persist_solid_save:
 persist_enter
 sub esp,8
 lea eax,[ebp-0x34]
 push eax
 mov eax,[edi+24]
 add eax,[edi]
 sub eax,0x70
 push eax
 push dword ptr [edi+20]
 push ebp
 push STORAGE
 push BASE
 call thermal_solid_save
 persist_exit 32
 mov edi,[ebp-0x130]
 persist_jump 0x3418fa
persist_solid_frame_enter:
 call scope_enter
 # Native entry has not pushed EBP yet. Predict the frame address.
 persist_enter
 sub esp,4
 mov eax,[edi+12]
 push eax
 push STORAGE
 push BASE
 call thermal_solid_frame_drop
 persist_exit 16
 push ebp
 mov ebp,esp
 push -1
 persist_jump 0x340e75
persist_solid_frame_leave:
 persist_enter
 sub esp,4
 push ebp
 push STORAGE
 push BASE
 call thermal_solid_frame_drop
 persist_exit 16
 call scope_leave
 mov esp,ebp
 pop ebp
 ret
persist_solid_descriptor_ctor:
 persist_enter
 sub esp,4
 push dword ptr [edi+24]
 push STORAGE
 push BASE
 call thermal_solid_descriptor_drop
 persist_exit 16
 mov edx,ecx
 xorps xmm0,xmm0
 persist_jump 0x33dcc5
persist_solid_load:
 # At 73F455 ECX is newly created body, ESI serialized body record.
 persist_enter
 sub esp,12
 push dword ptr [edi+4]
 push dword ptr [edi+24]
 mov eax,[edi+12]
 push dword ptr [eax+0x38]
 push STORAGE
 push BASE
 call thermal_solid_load
 persist_exit 32
 mov ecx,[ecx+0x11c]
 persist_jump 0x33f45b
persist_solid_descriptor_end:
 persist_enter
 sub esp,4
 mov eax,[edi+12]
 push dword ptr [eax+0x38]
 push STORAGE
 push BASE
 call thermal_solid_descriptor_drop
 persist_exit 16
 mov dword ptr [esp+0x78],0
 persist_jump 0x33f486

persist_capture:
 # Only detached block consumer 0x741AB8.
 pushfd
 push eax
 mov eax,BASE
 add eax,0x341abd
 cmp [ebp+4],eax
 pop eax
 jne 1f
 popfd
 persist_enter
 push dword ptr [ebp-0xa4]
 push dword ptr [ebp-0x9c]
 push STORAGE
 push BASE
 call thermal_persist_capture
 add esp,16
 push dword ptr [ebp-0x9c]
 push dword ptr [ebp]
 push STORAGE
 push BASE
 call thermal_solid_to_image
 persist_exit 16
 jmp 2f
1:
 popfd
2:
 cmp byte ptr [ebp-0x98],0
 persist_jump 0x340461
persist_append:
 persist_enter
 mov eax,[edi+12]
 lea eax,[eax+0x18]
 push eax
 push dword ptr [edi+4]
 push STORAGE
 push BASE
 call thermal_persist_append
 persist_exit 16
 lea edx,[esp+0x14]
 mov ecx,edi
 persist_jump 0x521f77
persist_read:
 persist_enter
 lea eax,[ebp-0x58]
 push eax
 push dword ptr [edi+4]
 push STORAGE
 push BASE
 call thermal_persist_read
 persist_exit 16
 cmp dword ptr [ebp-0x40],0x10
 push eax
 mov eax,BASE
 mov esi,[eax+0xb07504]
 pop eax
 persist_jump 0x521b2a
persist_restore:
 # Only original loader 0x73B343; never restore arbitrary images.
 pushfd
 push eax
 mov eax,BASE
 add eax,0x33b348
 cmp [ebp+4],eax
 pop eax
 jne 1f
 popfd
 persist_enter
 push dword ptr [ebp-0xb8]
 lea eax,[ebp-0x168]
 push eax
 push STORAGE
 push BASE
 call thermal_persist_restore
 persist_exit 16
 jmp 2f
1:
 popfd
2:
 lea ecx,[ebp-0x168]
 persist_jump 0x33ed05
persist_drop:
 persist_enter
 sub esp,4
 push dword ptr [edi+24]
 push STORAGE
 push BASE
 call thermal_persist_drop
 persist_exit 16
 push ebp
 mov ebp,esp
 push -1
 persist_jump 0x33ed55

scope_leave:
 pushfd
 pushad
 mov edx,DOMAIN
1:
 mov eax,[edx]
 test eax,eax
 jns 2f
 mov ecx,fs:[0x24]
 cmp ecx,[OWNER]
 jne 4f
 cmp dword ptr [NEST],0
 je 4f
 dec dword ptr [NEST]
 jmp 5f
2:
 cmp dword ptr [FAULT],0
 jne 5f
 test eax,eax
 jz 4f
 lea ecx,[eax-1]
 lock cmpxchg [edx],ecx
 jne 1b
 jmp 5f
4:
 mov dword ptr [FAULT],1
5:
 popad
 popfd
 ret

.globl fusion_lua_pcall
fusion_lua_pcall:
 call scope_enter
 # cdecl lua_pcall(L,nargs,nresults,errfunc). Copy args, original stack intact.
 push dword ptr [esp+16]
 push dword ptr [esp+16]
 push dword ptr [esp+16]
 push dword ptr [esp+16]
 mov eax,PCALL
 call eax
 add esp,16
 call scope_leave
 ret

.globl fusion_cross_gate
fusion_cross_gate:
 cmp dword ptr [ebp+0x458],6
 jne 1f
 push VISIT_RELEASE
 ret
1:
 cmp dword ptr [ebp+0x458],1
 push CROSS_CONT
 ret

.globl fusion_solid_entry
fusion_solid_entry:
 cmp dword ptr [ebp+0x458],2
 je 1f
 cmp dword ptr [ebp+0x458],3
 je 1f
 cmp dword ptr [ebp+0x458],5
 je 1f
 push UNSUPPORTED
 ret
1:
 push SOLID_CONT
 ret

.globl fusion_solid_tail
fusion_solid_tail:
 # EAX is the qualified world; resolve the actual destination class.
 mov eax,[eax+0x53c]
 test eax,eax
 jz 3f
 mov ecx,[ebp+196]
 test ecx,ecx
 jz 3f
 cmp ecx,[eax+0x24]
 jae 3f
 imul edx,ecx,0x290
 add edx,[eax+0x18]
 cmp [edx+0x30],ecx
 jne 3f
 cmp byte ptr [edx+0x8c],0
 jne 3f
 mov ecx,[edx+0x38]
 cmp ecx,1
 je 4f
 cmp ecx,2
 jne 3f
 # Legacy read-only solid preflight retains its class-1 contract.
 cmp dword ptr [ebp+0x458],2
 je 3f
4:
 mov [ebp+148],ecx
 cmp dword ptr [ebp+0x458],2
 jne 1f
 mov dword ptr [ebp+0x458],4
 jmp 2f
1:
 mov dword ptr [ebp+0x458],6
2:
 push VISIT_RELEASE
 ret
3:
 push UNSUPPORTED
 ret

.globl fusion_world
fusion_world:
 pushfd
 pushad
 mov ebp,STORAGE
 cmp dword ptr [ebp+72],1
 jne 1f
 cmp dword ptr [ebp+76],9
 jne 1f
 cmp dword ptr [ebp+0x458],6
 jne 1f
 cmp edi,[ebp+0x468]
 jne 1f
 mov ebx,esp
 and esp,-16
 sub esp,512
 fxsave [esp]
 sub esp,4
 push edi
 push ebp
 push BASE
 cld
 call thermal_solid_runtime_dispatch
 add esp,16
 fxrstor [esp]
 mov esp,ebx
1:
 popad
 popfd
 # Exact displaced V27 world_phase prefix. Preserve its saved EFLAGS.
 pushfd
 cmp dword ptr [STATE],1
 push WORLD_CONT
 ret

# Ordinary class-1 materials include powders implemented as CLiquidCell.
# Keep the existing factory, insertion, ownership and snapshot validation.
# Only relax the source/destination class matrix to 1->1. No solid/fires
# are accepted through this path; gas->gas retains its separate setter.
.equ ORD_VISIT_CONT,0xa1b20010
.equ ORD_VALIDATE_CONT,0xa1b20011
.equ ORD_PAIR_CONT,0xa1b20012
.equ ORD_PAIR_REJECT,0xa1b20013
.globl fusion_ordinary_visit
fusion_ordinary_visit:
 mov eax,edi
 cmp edi,1
 jne 3f
 cmp dword ptr [esi+0x38],1
 je 2f
 jmp 4f
3:
 cmp edi,2
 jne 1f
4:
 cmp dword ptr [esi+0x38],3
 jne 1f
 cmp dword ptr [ebp+232],-1
 jne 1f
 mov eax,3
 jmp 2f
1:
 xor eax,3
2:
 push ORD_VISIT_CONT
 ret
.globl fusion_ordinary_validate
fusion_ordinary_validate:
 mov eax,edi
 cmp edi,1
 jne 1f
 cmp dword ptr [edx+0x38],1
 je 2f
1:
 xor eax,3
2:
 push ORD_VALIDATE_CONT
 ret
.globl fusion_ordinary_pair
fusion_ordinary_pair:
 cmp dword ptr [esp+8],3
 jne 5f
 cmp dword ptr [esp+4],1
 jne 2f
 mov ecx,[edi+0x38]
 cmp ecx,1
 je 6f
 cmp ecx,2
 jne 2f
6:
 cmp byte ptr [ebx+0x1af],0
 jne 2f
 jmp 4f
5:
 cmp dword ptr [esp+8],1
 jne 7f
 cmp dword ptr [edi+0x38],1
 je 3f
 jmp 8f
7:
 cmp dword ptr [esp+8],2
 jne 1f
8:
 cmp dword ptr [edi+0x38],3
 jne 1f
 cmp dword ptr [esp+4],-1
 jne 1f
 mov ecx,3
 jmp 4f
3:
 mov ecx,1
4:
 mov [esp+12],ecx
1:
 cmp [edi+0x38],ecx
 jne 2f
 push ORD_PAIR_CONT
 ret
2:
 push ORD_PAIR_REJECT
 ret

# Both explicit and charged-pair solidification are dispatched by the same
# exclusive mode 6 owner window as fusion. No new game detour.
.equ FREEZE_PAIR_CONT,0xa1b20014
.globl fusion_freeze_tail
fusion_freeze_tail:
 cmp dword ptr [ebp+148],3
 jne 1f
 mov dword ptr [ebp+0x458],6
 jmp 2f
1:
 mov dword ptr [ebp+0x458],4
2:
 push VISIT_RELEASE
 ret

.globl fusion_freeze_pair_tail
fusion_freeze_pair_tail:
 cmp dword ptr [ebp+148],3
 je 3f
 cmp dword ptr [ebp+144],3
 jne 1f
3:
 mov dword ptr [ebp+0x458],6
 jmp 2f
1:
 mov dword ptr [ebp+0x458],4
2:
 push FREEZE_PAIR_CONT
 ret

# V32: add native CSolidCell to the pair proposal path. The worker may
# inspect this same visited cell, not its body or association. Ownership and
# single-cell cardinality are checked only by the exclusive dispatcher.
.equ PAIR_SOLID_VT,0xa1b20015
.equ PAIR_LIQUID_VT,0xa1b20016
.equ PAIR_LIQUID_CONT,0xa1b20017
.equ PAIR_GAS_CONT,0xa1b20018
.equ PAIR_WORLD_CONT,0xa1b20019
.equ PREFLIGHT_TYPE_CONT,0xa1b2001a
.equ PREFLIGHT_REJECT,0xa1b2001b
.globl fusion_pair_source
fusion_pair_source:
 cmp dword ptr [eax],PAIR_SOLID_VT
 jne 1f
 cmp [eax+0x48],ecx
 jne 2f
 cmp [eax+0x4c],edx
 jne 2f
 mov dword ptr [esp+8],3
 push PAIR_WORLD_CONT
 ret
1:
 cmp dword ptr [eax],PAIR_LIQUID_VT
 jne 3f
 push PAIR_LIQUID_CONT
 ret
3:
 push PAIR_GAS_CONT
 ret
2:
 push ORD_PAIR_REJECT
 ret

# Read-only legacy preflight retains geometry and all other guards, while
# allowing either native physical body class. The commit separately checks
# that the body type matches the actual registered material.
.globl fusion_preflight_type
fusion_preflight_type:
 cmp dword ptr [edx+8],0
 je 1f
 cmp dword ptr [edx+8],2
 je 1f
 push PREFLIGHT_REJECT
 ret
1:
 push PREFLIGHT_TYPE_CONT
 ret
