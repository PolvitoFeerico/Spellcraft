.intel_syntax noprefix
.code32
.text
# Relocation markers: storage 0x11223344, vtables 0x33445501..04,
# continuations 0x55667701..08. All internal calls are relative.
# Data: lock +64, active +68, state +72, op +76, x +80, y +84,
# value/result +88/+92; table +4096, 16384 buckets of 8 x 16 bytes.
# Entries: pointer +0, reserved +4, double bits +8/+12.
# width +96, height +100, remaining +104, successes +108, full +112,
# unsupported +116, batch +120, visited bitmap +256 (4096 bits).
# Material profiles at +0x201000, 65536 x 16 bytes.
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
 shr edx,2
 imul edx,edx,0x9e3779b1
 shr edx,18
 shl edx,7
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
 mov ecx,8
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
 mov ebx,eax
 mov esi,ecx
 mov edi,edx
 # Cheap bounds rejection; validate again while locked.
 sub ecx,[ebp+80]
 cmp ecx,[ebp+96]
 jae visit_done
 sub edx,[ebp+84]
 cmp edx,[ebp+100]
 jae visit_done
 call acquire
 cmp dword ptr [ebp+72],1
 jne visit_release
 sub esi,[ebp+80]
 cmp esi,[ebp+96]
 jae visit_release
 sub edi,[ebp+84]
 cmp edi,[ebp+100]
 jae visit_release
 imul edi,[ebp+96]
 add edi,esi
 bts dword ptr [ebp+256],edi
 jc visit_release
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
 mov ecx,8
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
 cmp dword ptr [ebp+76],3
 je visit_ok
 cmp dword ptr [ebp+76],2
 je default_read
 test edi,edi
 jz visit_full
 mov edx,edi
visit_found:
 cmp dword ptr [ebp+76],3
 je visit_clear
 cmp dword ptr [ebp+76],2
 je visit_read
 mov eax,[ebp+88]
 mov [edx+8],eax
 mov eax,[ebp+92]
 mov [edx+12],eax
 mov [edx],ebx
 jmp visit_ok
visit_clear:
 mov dword ptr [edx],0
 jmp visit_ok
visit_read:
 mov eax,[edx+8]
 mov [ebp+88],eax
 mov eax,[edx+12]
 mov [ebp+92],eax
visit_ok:
 inc dword ptr [ebp+108]
 mov eax,2
 jmp visit_complete
visit_unset:
 mov eax,3
 jmp visit_complete
visit_full:
 inc dword ptr [ebp+112]
 mov eax,4
 jmp visit_complete
visit_unsupported:
 inc dword ptr [ebp+116]
 mov eax,5
visit_complete:
 dec dword ptr [ebp+104]
 cmp dword ptr [ebp+120],0
 je visit_terminal
 cmp dword ptr [ebp+104],0
 jne visit_release
 mov eax,2
visit_terminal:
 mov [ebp+72],eax
visit_release:
 call release
visit_done:
 ret
default_read:
 mov eax,[ebx+0x14]
 test eax,eax
 jz visit_unset
 mov eax,[eax+0x30]
 test eax,eax
 jz visit_unset
 cmp eax,0xffff
 ja visit_unset
 shl eax,4
 lea edx,[ebp+eax+0x201000]
 cmp dword ptr [edx],1
 jne visit_unset
 mov eax,[edx+8]
 mov [ebp+88],eax
 mov eax,[edx+12]
 mov [ebp+92],eax
 jmp visit_ok
.org 0x600
# int submit(op,x,y,lo,hi,width,height,batch), cdecl
 push ebp
 push ebx
 push edi
 pushfd
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne submit_end
 mov eax,[esp+20]
 cmp eax,1
 jb submit_end
 cmp eax,3
 ja submit_end
 mov ecx,[esp+40]
 mov edx,[esp+44]
 cmp ecx,1
 jb submit_end
 cmp ecx,64
 ja submit_end
 cmp edx,1
 jb submit_end
 cmp edx,64
 ja submit_end
 mov edi,[esp+48]
 cmp edi,1
 ja submit_end
 test edi,edi
 jnz submit_batch
 cmp ecx,1
 jne submit_end
 cmp edx,1
 jne submit_end
 jmp submit_valid
submit_batch:
 cmp eax,2
 je submit_end
submit_valid:
 mov [ebp+76],eax
 mov [ebp+96],ecx
 mov [ebp+100],edx
 imul ecx,edx
 mov [ebp+104],ecx
 mov [ebp+120],edi
 mov eax,[esp+24]
 mov [ebp+80],eax
 mov eax,[esp+28]
 mov [ebp+84],eax
 mov eax,[esp+32]
 mov [ebp+88],eax
 mov eax,[esp+36]
 mov [ebp+92],eax
 xor eax,eax
 mov [ebp+108],eax
 mov [ebp+112],eax
 mov [ebp+116],eax
 lea edi,[ebp+256]
 mov ecx,128
 cld
 rep stosd
 cmp dword ptr [ebp+76],1
 jne submit_read
 mov dword ptr [ebp+68],1
submit_read:
 mov dword ptr [ebp+72],1
 mov ebx,1
submit_end:
 call release
 mov eax,ebx
 popfd
 pop edi
 pop ebx
 pop ebp
 ret
.org 0x740
# int poll(void* result,int finish): output double, batch, remaining, ok, full, unsupported.
# state 6: explicit partial completion (only for a batch)
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 mov ebx,[ebp+72]
 test ebx,ebx
 jz poll_end
 cmp ebx,1
 jne poll_copy
 cmp dword ptr [esp+16],0
 je poll_copy
 cmp dword ptr [ebp+120],1
 jne poll_copy
 mov ebx,6
poll_copy:
 mov edx,[esp+12]
 mov eax,[ebp+88]
 mov [edx],eax
 mov eax,[ebp+92]
 mov [edx+4],eax
 mov eax,[ebp+120]
 mov [edx+8],eax
 mov eax,[ebp+104]
 mov [edx+12],eax
 mov eax,[ebp+108]
 mov [edx+16],eax
 mov eax,[ebp+112]
 mov [edx+20],eax
 mov eax,[ebp+116]
 mov [edx+24],eax
 cmp ebx,2
 jb poll_end
 mov dword ptr [ebp+72],0
poll_end:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x800
# void cancel(): do not undo completed writes
 push ebp
 mov ebp,0x11223344
 call acquire
 mov dword ptr [ebp+72],0
 call release
 pop ebp
 ret
.org 0x840
# void reset(): new world; clear all temperatures and profiles
 push ebp
 push edi
 pushfd
 mov ebp,0x11223344
 call acquire
 mov dword ptr [ebp+72],0
 mov dword ptr [ebp+68],0
 lea edi,[ebp+4096]
 xor eax,eax
 mov ecx,786432
 cld
 rep stosd
 call release
 popfd
 pop edi
 pop ebp
 ret
.org 0x880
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
 lea ecx,[ebp+eax+0x201000]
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
.org 0x900
