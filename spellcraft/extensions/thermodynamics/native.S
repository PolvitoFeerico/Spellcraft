.intel_syntax noprefix
.code32
.text
# Relocation markers: storage 0x11223344, active 0x11223345, state 0x11223346,
# vtables 0x33445501..04, rel32 continuations 0x55667701..08.
# Data: lock +64, active +68, state +72, op +76, x +80, y +84,
# value/result +88/+92; table +4096, 16384 buckets of 4 x 16 bytes.
# Entries: pointer +0, reserved +4, double bits +8/+12.
# Material default table +0x101000, 65536 x 16 bytes: enabled +0, double +8/+12.
.macro life offset, continuation, kind
.org \offset
 pushfd
 cmp dword ptr [0x11223345],0
 je 1f
 pushad
 mov eax, ecx
 call invalidate
 popad
1:
 popfd
 push ebp
 mov ebp, esp
 .if \kind == 0
 push -1
 .elseif \kind == 1
 test byte ptr [ebp+8], 1
 .else
 push esi
 mov esi,ecx
 .endif
 .byte 0xe9
 .long \continuation
.endm
life 0x000,0x55667701,0
life 0x040,0x55667702,1
life 0x080,0x55667703,2
life 0x0c0,0x55667704,1
life 0x100,0x55667705,1
life 0x140,0x55667706,1
.macro visit_hook offset, continuation
.org \offset
 pushfd
 cmp dword ptr [0x11223346],1
 jne 1f
 pushad
 mov eax,esi
 mov ecx,ebx
 mov edx,[esp+0x4c]
 call visit
 popad
1:
 popfd
 mov eax,[esi]
 mov ecx,esi
 inc dword ptr [esp+0x2c]
 .byte 0xe9
 .long \continuation
.endm
visit_hook 0x180,0x55667707
visit_hook 0x1c0,0x55667708
.org 0x200
# eax = cell pointer; ebp = storage. returns edx = first entry
bucket:
 mov edx,eax
 shr edx,4
 imul edx,edx,0x9e3779b1
 shr edx,18
 shl edx,6
 lea edx,[ebp+edx+4096]
 ret
acquire:
 lock bts dword ptr [ebp+64],0
 jnc acquired
 pause
 jmp acquire
acquired:
 ret
release:
 mov dword ptr [ebp+64],0
 ret
invalidate:
 mov ebp,0x11223344
 cmp dword ptr [ebp+68],0
 je inv_done
 mov ebx,eax
 call acquire
 mov eax,ebx
 call bucket
 mov ecx,4
inv_loop:
 cmp [edx],ebx
 jne inv_next
 mov dword ptr [edx],0
inv_next:
 add edx,16
 loop inv_loop
 call release
inv_done:
 ret
visit:
 mov ebp,0x11223344
 cmp dword ptr [ebp+72],1
 jne visit_done
 cmp [ebp+80],ecx
 jne visit_done
 cmp [ebp+84],edx
 jne visit_done
 mov ebx,eax
 mov esi,ecx
 mov edi,edx
 call acquire
 cmp dword ptr [ebp+72],1
 jne visit_release
 cmp [ebp+80],esi
 jne visit_release
 cmp [ebp+84],edi
 jne visit_release
 mov eax,[ebx]
 cmp eax,0x33445501
 je visit_type
 cmp eax,0x33445502
 je visit_type
 cmp eax,0x33445503
 je visit_type
 cmp eax,0x33445504
 jne visit_unsupported
visit_type:
 mov eax,ebx
 call bucket
 xor edi,edi
 mov ecx,4
visit_find:
 cmp [edx],ebx
 je visit_found
 cmp dword ptr [edx],0
 jne visit_next
 test edi,edi
 cmovz edi,edx
visit_next:
 add edx,16
 loop visit_find
 cmp dword ptr [ebp+76],1
 jne visit_unset
 test edi,edi
 jz visit_full
 mov edx,edi
visit_found:
 cmp dword ptr [ebp+76],1
 jne visit_read
 mov eax,[ebp+88]
 mov [edx+8],eax
 mov eax,[ebp+92]
 mov [edx+12],eax
 mov [edx],ebx
 jmp visit_ok
visit_read:
 mov eax,[edx+8]
 mov [ebp+88],eax
 mov eax,[edx+12]
 mov [ebp+92],eax
visit_ok:
 mov dword ptr [ebp+72],2
 jmp visit_release
visit_unset:
 jmp default_read
 .fill 4,1,0x90
visit_full:
 mov dword ptr [ebp+72],4
 jmp visit_release
visit_unsupported:
 mov dword ptr [ebp+72],5
visit_release:
 call release
visit_done:
 ret
.org 0x400
# int submit(uint32 op,int32 x,int32 y,uint32 lo,uint32 hi)
# one global outstanding request; op 1 write, op 2 read
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne submit_end
 mov eax,[esp+12]
 cmp eax,1
 je submit_valid
 cmp eax,2
 jne submit_end
submit_valid:
 mov [ebp+76],eax
 mov eax,[esp+16]
 mov [ebp+80],eax
 mov eax,[esp+20]
 mov [ebp+84],eax
 mov eax,[esp+24]
 mov [ebp+88],eax
 mov eax,[esp+28]
 mov [ebp+92],eax
 cmp dword ptr [ebp+76],1
 jne submit_read
 mov dword ptr [ebp+68],1
submit_read:
 mov dword ptr [ebp+72],1
 mov ebx,1
submit_end:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x480
# int poll(void* result): 0 idle, 1 pending, 2 ok, 3 unset, 4 full, 5 unsupported
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 mov ebx,[ebp+72]
 cmp ebx,2
 jb poll_end
 jne poll_clear
 mov edx,[esp+12]
 mov eax,[ebp+88]
 mov [edx],eax
 mov eax,[ebp+92]
 mov [edx+4],eax
poll_clear:
 mov dword ptr [ebp+72],0
poll_end:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x4c0
# void cancel(): cancel or discard result, never undo a completed write
 push ebp
 mov ebp,0x11223344
 call acquire
 mov dword ptr [ebp+72],0
 call release
 pop ebp
 ret
.org 0x500
# void reset(): new world; clear temperatures and material defaults, not hooks
 push ebp
 push edi
 pushfd
 mov ebp,0x11223344
 call acquire
 mov dword ptr [ebp+72],0
 mov dword ptr [ebp+68],0
 lea edi,[ebp+4096]
 xor eax,eax
 mov ecx,524288
 cld
 rep stosd
 call release
 popfd
 pop edi
 pop ebp
 ret
.org 0x540
# EBX current cell, EBP storage; lock held. Resolve missing override lazily.
default_read:
 mov eax,[ebx+0x14]
 test eax,eax
 jz default_missing
 mov eax,[eax+0x30]
 test eax,eax
 jz default_missing
 cmp eax,0xffff
 ja default_missing
 shl eax,4
 lea edx,[ebp+eax+0x101000]
 cmp dword ptr [edx],1
 jne default_missing
 mov eax,[edx+8]
 mov [ebp+88],eax
 mov eax,[edx+12]
 mov [ebp+92],eax
 jmp visit_ok
default_missing:
 mov dword ptr [ebp+72],3
 jmp visit_release
.org 0x5a0
# int default_set(uint32 id,uint32 enabled,uint32 lo,uint32 hi)
 push ebp
 mov ebp,0x11223344
 mov eax,[esp+8]
 test eax,eax
 jz default_bad
 cmp eax,0xffff
 ja default_bad
 mov edx,[esp+12]
 cmp edx,1
 ja default_bad
 shl eax,4
 lea ecx,[ebp+eax+0x101000]
 call acquire
 mov eax,[esp+16]
 mov [ecx+8],eax
 mov eax,[esp+20]
 mov [ecx+12],eax
 mov [ecx],edx
 call release
 mov eax,1
 pop ebp
 ret
default_bad:
 xor eax,eax
 pop ebp
 ret
.org 0x600
