.intel_syntax noprefix
.code32
.text
# Markers: storage 0x11223344, active 0x11223345, state 0x11223346,
# vtables 0x33445501..04, continuations 0x55667701..0c.
# Header: lock +64, active +68, state +72, op +76, x/y +80/+84,
# source/value +88/+92, width/height +96/+100, remaining +104, ok +108,
# capacity +112, unsupported +116, batch +120, unset +124, numeric +128,
# fraction double +136, pair result B +144, candidate pointer/slot/worker/index +152..164,
# pair fractions +168/+176, visited bitmap +256. Overrides +0x1000; profiles +0x201000.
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
.macro visit_hook offset, continuation, direction
.org \offset
 pushfd
 cmp dword ptr [0x11223346],1
 jne 1f
 pushad
 mov eax,esi
 mov ecx,ebx
 mov edx,[esp+0x4c]
 push dword ptr [esp+0x6c]
 push \direction
 call dispatch_visit
 add esp,8
 popad
1:
 popfd
 mov eax,[esi]
 mov ecx,esi
 inc dword ptr [esp+0x2c]
 .byte 0xe9
 .long \continuation
.endm
visit_hook 0x180,0x55667707,-4
visit_hook 0x1c0,0x55667708,4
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
 cmp [ebp+152],ebx
 jne inv_bucket
 mov dword ptr [ebp+152],0
inv_bucket:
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
 cmp dword ptr [ebp+76],5
 je visit_release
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
 jmp material_visit
 nop
 nop
visit_resume:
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
 cmp eax,6
 ja submit_end
 cmp eax,5
 je submit_end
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
 cmp eax,6
 je submit_end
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
 jmp submit_filter
submit_resume:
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
# int poll(void* result,int finish): V7 adds axis at +44.
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 mov ebx,[ebp+72]
 cmp dword ptr [ebp+76],6
 je poll_other
 cmp dword ptr [ebp+120],3
 jne poll_normal
poll_other:
 xor ebx,ebx
 jmp poll_end
poll_normal:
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
 mov eax,[ebp+144]
 mov [edx+36],eax
 mov eax,[ebp+148]
 mov [edx+40],eax
 jmp poll_material
 .fill 4,1,0x90
poll_resume:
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
 mov dword ptr [ebp+152],0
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
 mov dword ptr [ebp+152],0
 lea edi,[ebp+4096]
 xor eax,eax
 mov ecx,789504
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
# Dispatch with original worker EDI, x ECX, y EDX, cell EAX.
# Caller passes direction and next slot, derived from the original scan.
dispatch_visit:
 cmp dword ptr [0x11223347],5
 je pair_visit
 jmp visit
# find an existing override by identity; EAX pointer, EDX record or zero.
pair_find:
 call bucket
 mov ecx,8
pair_find_loop:
 cmp [edx],eax
 je pair_find_done
 add edx,16
 loop pair_find_loop
 xor edx,edx
pair_find_done:
 ret
.org 0x940
pair_visit:
 jmp pair_v6
.org 0xb00
# ESI and EDI point to two distinct existing side records. Lock held.
# Return 2 on joint success, 7 on numeric failure. Never partially write.
pair_compute:
 sub esp,128
 movdqu [esp],xmm0
 movdqu [esp+16],xmm1
 movdqu [esp+32],xmm2
 movdqu [esp+48],xmm3
 movdqu [esp+64],xmm4
 movdqu [esp+80],xmm5
 stmxcsr [esp+96]
 mov dword ptr [esp+100],0x1f80
 ldmxcsr [esp+100]
 mov dword ptr [esp+104],0
 mov dword ptr [esp+108],0x3ff00000
 movsd xmm0,[esi+8]
 movsd xmm1,[edi+8]
 movsd xmm2,[ebp+168]
 movsd xmm3,[esp+104]
 subsd xmm3,xmm2
 mulsd xmm3,xmm0
 mulsd xmm2,xmm1
 addsd xmm3,xmm2
 movsd xmm2,[ebp+176]
 movsd xmm4,[esp+104]
 subsd xmm4,xmm2
 mulsd xmm4,xmm1
 mulsd xmm2,xmm0
 addsd xmm4,xmm2
 # Reject nonfinite outputs before clamping finite rounding excursions.
 movsd [esp+112],xmm3
 movsd [esp+120],xmm4
 mov eax,[esp+116]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pair_bad_numeric
 mov eax,[esp+124]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pair_bad_numeric
 movsd xmm5,xmm0
 minsd xmm5,xmm1
 maxsd xmm3,xmm5
 maxsd xmm4,xmm5
 maxsd xmm0,xmm1
 minsd xmm3,xmm0
 minsd xmm4,xmm0
 movsd [esi+8],xmm3
 movsd [edi+8],xmm4
 movsd [ebp+88],xmm3
 movsd [ebp+144],xmm4
 mov eax,2
 jmp pair_restore
pair_bad_numeric:
 mov eax,7
pair_restore:
 ldmxcsr [esp+96]
 movdqu xmm0,[esp]
 movdqu xmm1,[esp+16]
 movdqu xmm2,[esp+32]
 movdqu xmm3,[esp+48]
 movdqu xmm4,[esp+64]
 movdqu xmm5,[esp+80]
 add esp,128
 ret
.org 0xc80
# int pair_submit(int32 x,int32 y,uint32 fa_lo,uint32 fa_hi,uint32 fb_lo,uint32 fb_hi,uint32 axis)
 push ebp
 mov ebp,0x11223344
 call acquire
 xor eax,eax
 cmp dword ptr [ebp+72],0
 jne pair_submit_done
 mov ecx,[esp+32]
 cmp ecx,1
 ja pair_submit_done
 mov edx,[esp+8]
 test ecx,ecx
 jz pair_submit_check
 mov edx,[esp+12]
pair_submit_check:
 and edx,511
 cmp edx,511
 je pair_submit_done
 mov [ebp+196],ecx
 mov ecx,[esp+8]
 mov [ebp+80],ecx
 mov ecx,[esp+12]
 mov [ebp+84],ecx
 mov ecx,[esp+16]
 mov [ebp+168],ecx
 mov ecx,[esp+20]
 mov [ebp+172],ecx
 mov ecx,[esp+24]
 mov [ebp+176],ecx
 mov ecx,[esp+28]
 mov [ebp+180],ecx
 jmp pair_filter_submit
 .fill 5,1,0x90
pair_submit_resume:
 mov dword ptr [ebp+120],2
 mov dword ptr [ebp+76],5
 mov dword ptr [ebp+68],1
 mov dword ptr [ebp+72],1
 mov eax,1
pair_submit_done:
 call release
 pop ebp
 ret
.org 0xd40
# V7: explicit horizontal/vertical contact; only visits in the same job.
# Axis +196: 0 horizontal, 1 vertical. Scratch and sample layout as V6.
pair_v6:
 mov ebp,0x11223344
 cmp dword ptr [ebp+72],1
 jne v6_done
 mov ebx,eax
 # Cheap bounds rejection; validate again under the lock.
 mov esi,ecx
 cmp dword ptr [ebp+196],1
 je v7_fast_vertical
 cmp edx,[ebp+84]
 jne v6_done
 mov eax,ecx
 sub eax,[ebp+80]
 cmp eax,1
 ja v6_done
 jmp v7_fast_ok
v7_fast_vertical:
 cmp ecx,[ebp+80]
 jne v6_done
 mov eax,edx
 sub eax,[ebp+84]
 cmp eax,1
 ja v6_done
v7_fast_ok:
 call acquire
 cmp dword ptr [ebp+72],1
 jne v6_release
 cmp dword ptr [ebp+76],5
 jne v6_release
 cmp dword ptr [ebp+196],1
 je v7_vertical
 cmp edx,[ebp+84]
 jne v6_release
 sub esi,[ebp+80]
 cmp esi,1
 ja v6_release
 jmp v7_bounds_ok
v7_vertical:
 cmp esi,[ebp+80]
 jne v6_release
 mov esi,edx
 sub esi,[ebp+84]
 cmp esi,1
 ja v6_release
v7_bounds_ok:
 mov eax,[esp+8]
 sub eax,[esp+4]
 cmp [eax],ebx
 jne v6_release
 push eax
 mov eax,[ebx]
 cmp eax,0x33445501
 je v6_type
 cmp eax,0x33445502
 je v6_type
 cmp eax,0x33445503
 je v6_type
 cmp eax,0x33445504
 jne v6_unsupported
v6_type:
 jmp pair_material
 nop
 nop
pair_resume:
 xor ecx,ecx
 test edx,edx
 jnz v6_source
 call profile
 test edx,edx
 jz v6_unset
 mov ecx,edx
v6_source:
 mov [ebp+0x428],edx
 mov [ebp+0x42c],ecx
 cmp dword ptr [ebp+152],0
 je v6_sample
 cmp [ebp+160],edi
 jne v6_sample
 cmp [ebp+164],esi
 je v6_sample
 cmp [ebp+152],ebx
 je v6_sample
 mov eax,[esp]
 cmp dword ptr [ebp+196],1
 je v7_vertical_slot
 sub eax,[esp+8]
 jmp v7_slot_check
v7_vertical_slot:
 # Native y loop decrements, so the preceding sample must be below.
 test esi,esi
 jnz v6_sample
 add eax,2048
v7_slot_check:
 cmp eax,[ebp+156]
 jne v6_sample
 mov ecx,[ebp+152]
 cmp [eax],ecx
 jne v6_sample
 # Revalidate the first sample without dereferencing the retained cell.
 mov eax,ecx
 call pair_find
 cmp dword ptr [ebp+184],0
 je v6_first_override
 test edx,edx
 jnz v6_sample
 mov edx,[ebp+184]
 cmp dword ptr [edx],1
 jne v6_sample
 jmp v6_first_value
v6_first_override:
 test edx,edx
 jz v6_sample
v6_first_value:
 mov eax,[edx+8]
 cmp eax,[ebp+188]
 jne v6_sample
 mov eax,[edx+12]
 cmp eax,[ebp+192]
 jne v6_sample
 # Copy both sources to private scratch records ordered left/right or top/bottom.
 mov ecx,esi
 shl ecx,4
 lea edi,[ebp+ecx+0x400]
 mov [edi],ebx
 mov eax,[ebp+0x428]
 mov [edi+4],eax
 mov ecx,[eax+8]
 mov [edi+8],ecx
 mov ecx,[eax+12]
 mov [edi+12],ecx
 xor esi,1
 shl esi,4
 lea edi,[ebp+esi+0x400]
 mov eax,[ebp+152]
 mov [edi],eax
 mov [edi+4],edx
 mov eax,[edx+8]
 mov [edi+8],eax
 mov eax,[edx+12]
 mov [edi+12],eax
 lea esi,[ebp+0x400]
 lea edi,[ebp+0x410]
 call pair_compute
 cmp eax,2
 jne v6_fail
 xor edi,edi
 call v6_reserve
 test eax,eax
 jz v6_full
 mov [ebp+0x420],eax
 mov edi,eax
 lea esi,[ebp+0x410]
 call v6_reserve
 test eax,eax
 jz v6_full
 mov [ebp+0x424],eax
 lea esi,[ebp+0x400]
 mov edx,[ebp+0x420]
 call v6_write
 lea esi,[ebp+0x410]
 mov edx,[ebp+0x424]
 call v6_write
 mov eax,2
 jmp v6_fail
v6_sample:
 mov [ebp+152],ebx
 pop eax
 mov [ebp+156],eax
 mov [ebp+160],edi
 mov [ebp+164],esi
 mov eax,[ebp+0x42c]
 mov [ebp+184],eax
 mov edx,[ebp+0x428]
 mov eax,[edx+8]
 mov [ebp+188],eax
 mov eax,[edx+12]
 mov [ebp+192],eax
 jmp v6_release
v6_full:
 mov eax,4
 jmp v6_fail
v6_unsupported:
 mov eax,5
 jmp v6_fail
v6_unset:
 mov eax,3
v6_fail:
 add esp,4
 call pair_complete
v6_release:
 call release
v6_done:
 ret
# ESI scratch, EDI excluded slot; EAX=destination, 1 unchanged, 0 full.
v6_reserve:
 mov edx,[esi+4]
 mov eax,[esi+8]
 cmp eax,[edx+8]
 jne v6_changed
 mov eax,[esi+12]
 cmp eax,[edx+12]
 jne v6_changed
 mov eax,1
 ret
v6_changed:
 push ebx
 mov ebx,[esi]
 mov eax,ebx
 call bucket
 xor eax,eax
 mov ecx,8
v6_search:
 cmp [edx],ebx
 je v6_found
 cmp dword ptr [edx],0
 jne v6_next
 cmp edx,edi
 je v6_next
 test eax,eax
 cmovz eax,edx
v6_next:
 add edx,16
 loop v6_search
 pop ebx
 ret
v6_found:
 mov eax,edx
 pop ebx
 ret
v6_write:
 cmp edx,1
 je v6_write_done
 mov eax,[esi+8]
 mov [edx+8],eax
 mov eax,[esi+12]
 mov [edx+12],eax
 mov eax,[esi]
 mov [edx],eax
v6_write_done:
 ret
.org 0x1200
# Worker entry: expire a candidate belonging to this worker before a new scan.
 pushfd
 cmp dword ptr [0x11223346],1
 jne worker_continue
 pushad
 mov ebp,0x11223344
 call acquire
 cmp dword ptr [ebp+72],1
 jne worker_release
 cmp dword ptr [ebp+76],5
 jne worker_release
 cmp [ebp+160],ecx
 jne worker_release
 mov dword ptr [ebp+152],0
worker_release:
 call release
 popad
worker_continue:
 popfd
 push ebp
 mov ebp,esp
 and esp,-8
 .byte 0xe9
 .long 0x55667709
.org 0x1280
# Read material ID only from the current engine-owned cell (EBX).
# 0 denotes absent or out of supported ID range.
material_id:
 mov eax,[ebx+0x14]
 test eax,eax
 jz material_missing
 mov eax,[eax+0x30]
 cmp eax,65535
 ja material_missing
 ret
material_missing:
 xor eax,eax
 ret
material_visit:
 call material_id
 mov [ebp+200],eax
 cmp dword ptr [ebp+76],6
 je scan_material
 cmp dword ptr [ebp+76],4
 jne material_visit_continue
 cmp dword ptr [ebp+204],0
 je material_visit_continue
 cmp eax,[ebp+204]
 jne material_visit_reject
material_visit_continue:
 mov eax,ebx
 call bucket
 jmp visit_resume
material_visit_reject:
 jmp visit_unsupported
submit_filter:
 mov eax,[esp+60]
 mov [ebp+204],eax
 mov dword ptr [ebp+200],0
 xor eax,eax
 cmp dword ptr [ebp+76],6
 jne submit_filter_done
 lea edi,[ebp+0x301000]
 mov ecx,2048
 cld
 rep stosd
submit_filter_done:
 mov [ebp+108],eax
 jmp submit_resume
poll_material:
 mov eax,[ebp+196]
 mov [edx+44],eax
 mov eax,[ebp+200]
 mov [edx+48],eax
 jmp poll_resume
pair_filter_submit:
 mov ecx,[esp+36]
 mov [ebp+204],ecx
 mov ecx,[esp+40]
 mov [ebp+208],ecx
 mov dword ptr [ebp+152],0
 jmp pair_submit_resume
pair_material:
 call material_id
 mov ecx,[ebp+esi*4+204]
 test ecx,ecx
 jz pair_material_continue
 cmp eax,ecx
 jne pair_material_reject
pair_material_continue:
 mov eax,ebx
 call pair_find
 jmp pair_resume
pair_material_reject:
 jmp v6_unsupported
# Preserve flags/registers, hold side lock across original material store
# and candidate invalidation. Existing overrides survive in-place changes.
.org 0x1380
material_solid:
 pushfd
 pushad
 mov ebp,0x11223344
 call acquire
 mov [esi+0x14],ecx
 cmp [ebp+152],esi
 jne solid_release
 mov dword ptr [ebp+152],0
solid_release:
 call release
 popad
 popfd
 test ecx,ecx
 .byte 0xe9
 .long 0x5566770a
.org 0x13c0
material_liquid:
 pushfd
 pushad
 mov ebp,0x11223344
 call acquire
 mov [esi+0x14],ecx
 cmp [ebp+152],esi
 jne liquid_release
 mov dword ptr [ebp+152],0
liquid_release:
 call release
 popad
 popfd
 mov ecx,esi
 .byte 0xe9
 .long 0x5566770b
.org 0x1400
material_common:
 mov eax,[ebp+0xc]
 pushfd
 pushad
 mov ebp,0x11223344
 call acquire
 mov [ecx+0x14],eax
 cmp [ebp+152],ecx
 jne common_release
 mov dword ptr [ebp+152],0
common_release:
 call release
 popad
 popfd
 .byte 0xe9
 .long 0x5566770c
.org 0x1440
# Scan collects IDs only, not pointers or thermal records. EDI = local index.
scan_material:
 test eax,eax
 jz scan_unset
 mov [ebp+edi*2+0x301000],ax
 jmp visit_ok
scan_unset:
 jmp visit_unset
.org 0x1480
# int scan_collect(uint16_t *ids, uint32_t *stats, int finish)
# stats: remaining, valid, unsupported, unset. 0 idle/other, 1 pending,
# 2 complete, 6 partial. Copy only a terminal result under lock.
 push ebp
 push ebx
 push esi
 push edi
 pushfd
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+76],6
 jne scan_collect_end
 mov ebx,[ebp+72]
 test ebx,ebx
 jz scan_collect_end
 mov edx,[esp+28]
 mov eax,[ebp+104]
 mov [edx],eax
 mov eax,[ebp+108]
 mov [edx+4],eax
 mov eax,[ebp+116]
 mov [edx+8],eax
 mov eax,[ebp+124]
 mov [edx+12],eax
 cmp ebx,1
 jne scan_copy
 cmp dword ptr [esp+32],0
 je scan_collect_end
 mov ebx,6
scan_copy:
 lea esi,[ebp+0x301000]
 mov edi,[esp+24]
 mov ecx,2048
 cld
 rep movsd
 mov dword ptr [ebp+72],0
scan_collect_end:
 call release
 mov eax,ebx
 popfd
 pop edi
 pop esi
 pop ebx
 pop ebp
 ret
.org 0x1540
# Pair batch: 64 records of 36 bytes at +0x303000.
# x,y,axis,expected A/B, fraction A low/high, fraction B low/high.
# header +212 skipped, +216 total. Existing counters and remaining reused.
# Pair result codes: 2 success, 3 unset, 4 capacity, 5 unsupported, 7 numeric, 8 timeout.
pair_complete:
 mov dword ptr [ebp+152],0
 cmp dword ptr [ebp+120],3
 je batch_result
 mov [ebp+72],eax
 ret
batch_result:
 cmp eax,2
 jne batch_not_ok
 inc dword ptr [ebp+108]
 jmp batch_next
batch_not_ok:
 cmp eax,3
 jne batch_not_unset
 inc dword ptr [ebp+124]
 jmp batch_next
batch_not_unset:
 cmp eax,4
 jne batch_not_full
 inc dword ptr [ebp+112]
 jmp batch_next
batch_not_full:
 cmp eax,5
 jne batch_not_unsupported
 inc dword ptr [ebp+116]
 jmp batch_next
batch_not_unsupported:
 cmp eax,8
 jne batch_numeric
 inc dword ptr [ebp+212]
 jmp batch_next
batch_numeric:
 inc dword ptr [ebp+128]
batch_next:
 dec dword ptr [ebp+104]
 jnz batch_load
 mov dword ptr [ebp+72],2
 ret
batch_load:
 mov eax,[ebp+216]
 sub eax,[ebp+104]
 imul eax,eax,36
 lea edx,[ebp+eax+0x303000]
 mov eax,[edx]
 mov [ebp+80],eax
 mov eax,[edx+4]
 mov [ebp+84],eax
 mov eax,[edx+8]
 mov [ebp+196],eax
 mov eax,[edx+12]
 mov [ebp+204],eax
 mov eax,[edx+16]
 mov [ebp+208],eax
 mov eax,[edx+20]
 mov [ebp+168],eax
 mov eax,[edx+24]
 mov [ebp+172],eax
 mov eax,[edx+28]
 mov [ebp+176],eax
 mov eax,[edx+32]
 mov [ebp+180],eax
 ret
.org 0x1680
# int batch_submit(const void* entries, uint32_t count). One mailbox.
 push ebp
 push ebx
 push esi
 push edi
 pushfd
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne batch_submit_end
 mov ecx,[esp+28]
 cmp ecx,1
 jb batch_submit_end
 cmp ecx,64
 ja batch_submit_end
 mov esi,[esp+24]
 mov edi,esi
 # Validate all axes, boundaries and nonzero material IDs before publishing.
batch_validate:
 mov eax,[edi+8]
 cmp eax,1
 ja batch_submit_end
 mov edx,[edi+eax*4]
 and edx,511
 cmp edx,511
 je batch_submit_end
 mov edx,[edi+12]
 test edx,edx
 jz batch_submit_end
 cmp edx,65535
 ja batch_submit_end
 mov edx,[edi+16]
 test edx,edx
 jz batch_submit_end
 cmp edx,65535
 ja batch_submit_end
 add edi,36
 loop batch_validate
 mov ecx,[esp+28]
 mov [ebp+216],ecx
 mov [ebp+104],ecx
 imul ecx,ecx,9
 lea edi,[ebp+0x303000]
 cld
 rep movsd
 xor eax,eax
 mov [ebp+108],eax
 mov [ebp+112],eax
 mov [ebp+116],eax
 mov [ebp+124],eax
 mov [ebp+128],eax
 mov [ebp+152],eax
 mov [ebp+212],eax
 mov dword ptr [ebp+120],3
 mov dword ptr [ebp+76],5
 mov dword ptr [ebp+68],1
 call batch_load
 mov dword ptr [ebp+72],1
 mov ebx,1
batch_submit_end:
 call release
 mov eax,ebx
 popfd
 pop edi
 pop esi
 pop ebx
 pop ebp
 ret
.org 0x1780
# int batch_collect(uint32_t* stats,int finish,uint32_t skip_remaining).
# skip_remaining only expires the same pending entry, never a later one.
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+76],5
 jne batch_collect_end
 cmp dword ptr [ebp+120],3
 jne batch_collect_end
 mov ebx,[ebp+72]
 test ebx,ebx
 jz batch_collect_end
 cmp ebx,1
 jne batch_collect_copy
 cmp dword ptr [esp+16],0
 je batch_collect_skip
 mov ebx,6
 jmp batch_collect_copy
batch_collect_skip:
 mov eax,[esp+20]
 test eax,eax
 jz batch_collect_copy
 cmp eax,[ebp+104]
 jne batch_collect_copy
 mov eax,8
 call pair_complete
 mov ebx,[ebp+72]
batch_collect_copy:
 mov edx,[esp+12]
 mov eax,[ebp+104]
 mov [edx],eax
 mov eax,[ebp+108]
 mov [edx+4],eax
 mov eax,[ebp+112]
 mov [edx+8],eax
 mov eax,[ebp+116]
 mov [edx+12],eax
 mov eax,[ebp+124]
 mov [edx+16],eax
 mov eax,[ebp+128]
 mov [edx+20],eax
 mov eax,[ebp+212]
 mov [edx+24],eax
 cmp ebx,1
 je batch_collect_end
 mov dword ptr [ebp+72],0
 mov dword ptr [ebp+152],0
batch_collect_end:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x1840
