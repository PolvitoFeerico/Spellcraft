.intel_syntax noprefix
.code32
.text
# Markers: storage 0x11223344, active 0x11223345, state 0x11223346,
# vtables 0x33445501..04, continuations 0x55667701..08.
# Header: lock +64, active +68, state +72, op +76, x/y +80/+84,
# source/value +88/+92, width/height +96/+100, remaining +104, ok +108,
# capacity +112, unsupported +116, batch +120, unset +124, numeric +128,
# fraction double +136, visited bitmap +256. Overrides +0x1000; profiles +0x201000.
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
 cmp dword ptr [ebp+76],4
 je source_default
 cmp dword ptr [ebp+76],2
 je default_read
 test edi,edi
 jz visit_full
 mov edx,edi
visit_found:
 cmp dword ptr [ebp+76],3
 je visit_clear
 cmp dword ptr [ebp+76],4
 je source_existing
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
 inc dword ptr [ebp+124]
 mov eax,3
 jmp visit_complete
visit_full:
 inc dword ptr [ebp+112]
 mov eax,4
 jmp visit_complete
visit_unsupported:
 inc dword ptr [ebp+116]
 mov eax,5
 jmp visit_complete
visit_numeric:
 inc dword ptr [ebp+128]
 mov eax,7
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
# Returns EDX profile or zero. EDI free override slot preserved.
profile:
 mov eax,[ebx+0x14]
 test eax,eax
 jz profile_missing
 mov eax,[eax+0x30]
 test eax,eax
 jz profile_missing
 cmp eax,0xffff
 ja profile_missing
 shl eax,4
 lea edx,[ebp+eax+0x201000]
 cmp dword ptr [edx],1
 jne profile_missing
 ret
profile_missing:
 xor edx,edx
 ret
default_read:
 call profile
 test edx,edx
 jz visit_unset
 jmp visit_read
# Source relaxation: use only this visited cell, no neighbor pointer.
source_default:
 call profile
 test edx,edx
 jz visit_unset
 jmp source_compute
source_existing:
 mov edi,edx
source_compute:
 # EDX old temperature record (override or profile), EDI destination or zero.
 # Preserve the complete SSE state we touch; mask exceptions temporarily.
 sub esp,64
 movdqu [esp],xmm0
 movdqu [esp+16],xmm1
 movdqu [esp+32],xmm2
 stmxcsr [esp+48]
 mov dword ptr [esp+52],0x1f80
 ldmxcsr [esp+52]
 movsd xmm0,[edx+8]
 movsd xmm1,[ebp+136]
 # Tnew = Told*(1-f) + Tsource*f; no overshoot mathematically.
 mov dword ptr [esp+56],0
 mov dword ptr [esp+60],0x3ff00000
 movsd xmm2,[esp+56]
 subsd xmm2,xmm1
 mulsd xmm0,xmm2
 mulsd xmm1,[ebp+88]
 addsd xmm0,xmm1
 # Clamp rounding to the interval, keeping NaN available for rejection.
 ucomisd xmm0,xmm0
 jp source_result
 movsd xmm1,[edx+8]
 movsd xmm2,[ebp+88]
 minsd xmm1,xmm2
 maxsd xmm0,xmm1
 movsd xmm1,[edx+8]
 maxsd xmm1,xmm2
 minsd xmm0,xmm1
source_result:
 movsd [esp+56],xmm0
 mov eax,[esp+56]
 mov ecx,[esp+60]
 ldmxcsr [esp+48]
 movdqu xmm0,[esp]
 movdqu xmm1,[esp+16]
 movdqu xmm2,[esp+32]
 add esp,64
 mov esi,ecx
 and esi,0x7ff00000
 cmp esi,0x7ff00000
 je visit_numeric
 # No change: no override allocation.
 cmp eax,[edx+8]
 jne source_store
 cmp ecx,[edx+12]
 je source_ok
source_store:
 test edi,edi
 jz visit_full
 mov [edi+8],eax
 mov [edi+12],ecx
 mov [edi],ebx
source_ok:
 cmp dword ptr [ebp+120],0
 jne visit_ok
 mov [ebp+88],eax
 mov [ebp+92],ecx
 jmp visit_ok
.org 0x600
# int submit(op,x,y,lo,hi,w,h,batch,fraction_lo,fraction_hi)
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
 cmp eax,4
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
 mov eax,[esp+52]
 mov [ebp+136],eax
 mov eax,[esp+56]
 mov [ebp+140],eax
 xor eax,eax
 mov [ebp+108],eax
 mov [ebp+112],eax
 mov [ebp+116],eax
 mov [ebp+124],eax
 mov [ebp+128],eax
 lea edi,[ebp+256]
 mov ecx,128
 cld
 rep stosd
 cmp dword ptr [ebp+76],1
 je submit_active
 cmp dword ptr [ebp+76],4
 jne submit_read
submit_active:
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
# int poll(void* result,int finish): double, batch, remaining, ok, full, unsupported, unset, numeric.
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
 mov eax,[ebp+124]
 mov [edx+28],eax
 mov eax,[ebp+128]
 mov [edx+32],eax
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
 push ebp
 mov ebp,0x11223344
 call acquire
 mov dword ptr [ebp+72],0
 call release
 pop ebp
 ret
.org 0x840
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
