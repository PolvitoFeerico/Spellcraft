.intel_syntax noprefix
.code32
.text
# Markers: storage 0x11223344, active 0x11223345, state 0x11223346,
# vtables 0x33445501..06 (05 worker, 06 world), continuations 0x55667701..0c.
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
 mov dword ptr [edx+4],0
 mov [edx],ebx
 jmp visit_ok
visit_clear:
 mov dword ptr [edx],0
 jmp visit_ok
visit_read:
 call phase_read
visit_read_resume:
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
 mov dword ptr [edi+4],0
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
 cmp eax,8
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
 cmp eax,7
 jae submit_end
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
 je submit_active
 cmp dword ptr [ebp+76],7
 jb submit_read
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
 mov ecx,0x260c00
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
 call phase_pair_compute
 jmp v19_pair_gate
 .fill 4,1,0x90
v19_pair_resume:
 xor edi,edi
 call phase_pair_reserve
 test eax,eax
 jz v6_full
 mov [ebp+0x420],eax
 mov edi,eax
 lea esi,[ebp+0x410]
 call phase_pair_reserve
 test eax,eax
 jz v6_full
 mov [ebp+0x424],eax
 lea esi,[ebp+0x400]
 mov edx,[ebp+0x420]
 call phase_pair_write
 lea esi,[ebp+0x410]
 mov edx,[ebp+0x424]
 call phase_pair_write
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
 call v19_pair_finish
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
 mov dword ptr [edx+4],0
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
.org 0x1380
material_solid:
 pushfd
 pushad
 mov ebp,0x11223344
 call acquire
 cmp [esi+0x14],ecx
 mov [esi+0x14],ecx
 je solid_unchanged
 push eax
 push ecx
 mov eax,esi
 call phase_invalidate
 pop ecx
 pop eax
solid_unchanged:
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
 cmp [esi+0x14],ecx
 mov [esi+0x14],ecx
 je liquid_unchanged
 push eax
 push ecx
 mov eax,esi
 call phase_invalidate
 pop ecx
 pop eax
liquid_unchanged:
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
 cmp [ecx+0x14],eax
 mov [ecx+0x14],eax
 je common_unchanged
 push eax
 push ecx
 mov eax,ecx
 call phase_invalidate
 pop ecx
 pop eax
common_unchanged:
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
# V10: separate latent energy doubles indexed by override record (+0x303000).
# Override +4: 0 sensible, +1 heating plateau, -1 cooling plateau.
# Rules at +0x504000: two immutable 32-byte records per material (heat/cool).
# Rule: destination +0, threshold +8, latent limit +16, source C +24.
# Request result progress +224/+228, direction +232; all protected by lock.
phase_managed:
 # EAX material ID, EAX boolean result, clobbers ECX only.
 shl eax,6
 lea ecx,[ebp+eax+0x504000]
 mov eax,[ecx]
 or eax,[ecx+32]
 ret
phase_invalidate:
 # EAX cell identity, called after original setter, under side lock.
 call pair_find
 test edx,edx
 jz phase_invalidate_done
 mov dword ptr [edx+4],0
phase_invalidate_done:
 ret
phase_read:
 mov eax,[edx+4]
 mov [ebp+232],eax
 test eax,eax
 jz phase_read_done
 mov eax,[edx+0x303000]
 mov [ebp+224],eax
 mov eax,[edx+0x303004]
 mov [ebp+228],eax
phase_read_done:
 ret
phase_visit:
 # EAX actual material, EBX current cell, lock held. Require expected ID.
 cmp eax,[ebp+204]
 jne visit_unsupported
 mov eax,ebx
 call bucket
 xor edi,edi
 mov ecx,8
phase_find:
 cmp [edx],ebx
 je phase_found
 cmp dword ptr [edx],0
 jne phase_next
 test edi,edi
 cmovz edi,edx
phase_next:
 add edx,16
 loop phase_find
 call profile
 test edx,edx
 jz visit_unset
 jmp phase_rule
phase_found:
 mov edi,edx
phase_rule:
 mov eax,[ebp+200]
 test eax,eax
 jz visit_unsupported
 shl eax,6
 lea esi,[ebp+eax+0x504000]
 # Find the capacity of the source material independently of direction.
 mov eax,esi
 cmp dword ptr [eax],0
 jne phase_capacity_found
 add eax,32
 cmp dword ptr [eax],0
 je visit_unsupported
phase_capacity_found:
 # EDX source, EDI existing/free destination, ESI heating rule base.
 # Preserve all touched SIMD registers and MXCSR. EAX points to a valid rule.
 sub esp,96
 movdqu [esp],xmm0
 movdqu [esp+16],xmm1
 movdqu [esp+32],xmm2
 movdqu [esp+48],xmm3
 stmxcsr [esp+64]
 mov dword ptr [esp+68],0x1f80
 ldmxcsr [esp+68]
 movsd xmm3,[ebp+88]
 cmp dword ptr [ebp+76],8
 jne phase_energy_ready
 # Reservoir step: Q=(Tsource-Tcell)*f*C. f uses the declared C;
 # reject a mismatch against the registered phase capacity.
 mov ecx,[eax+24]
 cmp ecx,[ebp+236]
 jne phase_rejected
 mov ecx,[eax+28]
 cmp ecx,[ebp+240]
 jne phase_rejected
 subsd xmm3,[edx+8]
 mulsd xmm3,[ebp+136]
 mulsd xmm3,[eax+24]
phase_energy_ready:
 movsd [esp+72],xmm3
 mov ecx,[esp+76]
 and ecx,0x7ff00000
 cmp ecx,0x7ff00000
 je phase_numeric
 pxor xmm2,xmm2
 ucomisd xmm3,xmm2
 je phase_noop
 mov ecx,[edx+4]
 test ecx,ecx
 jnz phase_direction
 mov ecx,1
 test dword ptr [esp+76],0x80000000
 jz phase_direction
 mov ecx,-1
phase_direction:
 cmp ecx,1
 je phase_rule_check
 add esi,32
phase_rule_check:
 cmp dword ptr [esi],0
 jne phase_rule_present
 # No transition in this direction: ordinary sensible heat at known C.
 # An active plateau must always have its original rule.
 cmp dword ptr [edx+4],0
 jne phase_rejected
 movapd xmm1,xmm3
 divsd xmm1,[eax+24]
 addsd xmm1,[edx+8]
 pxor xmm0,xmm0
 xor ecx,ecx
 jmp phase_validate
phase_rule_present:
 movsd xmm0,[edx+8]
 subsd xmm0,[esi+8]
 mulsd xmm0,[esi+24]
 addsd xmm0,xmm3
 pxor xmm2,xmm2
 cmp ecx,1
 je phase_progress
 subsd xmm2,xmm0
 movapd xmm0,xmm2
phase_progress:
 cmp dword ptr [edx+4],0
 je phase_available
 addsd xmm0,[edx+0x303000]
phase_available:
 movsd [esp+72],xmm0
 mov eax,[esp+76]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je phase_numeric
 pxor xmm2,xmm2
 ucomisd xmm0,xmm2
 jb phase_sensible
 ucomisd xmm0,[esi+16]
 jae phase_required
 movsd xmm1,[esi+8]
 ucomisd xmm0,xmm2
 jne phase_validate
 xor ecx,ecx
 jmp phase_validate
phase_sensible:
 divsd xmm0,[esi+24]
 movsd xmm1,[esi+8]
 cmp ecx,1
 jne phase_sensible_cool
 addsd xmm1,xmm0
 jmp phase_reverse_check
phase_sensible_cool:
 subsd xmm1,xmm0
phase_reverse_check:
 # A reversal past the opposite threshold must be split, not skip another phase.
 cmp dword ptr [edx+4],0
 je phase_sensible_done
 cmp ecx,1
 jne phase_reverse_heat
 cmp dword ptr [esi+32],0
 je phase_sensible_done
 ucomisd xmm1,[esi+40]
 jbe phase_rejected
 jmp phase_sensible_done
phase_reverse_heat:
 cmp dword ptr [esi-32],0
 je phase_sensible_done
 ucomisd xmm1,[esi-24]
 jae phase_rejected
phase_sensible_done:
 pxor xmm0,xmm0
 xor ecx,ecx
phase_validate:
 movsd [esp+80],xmm1
 mov eax,[esp+84]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je phase_numeric
 # IEEE double -273.15 (Celsius absolute zero).
 mov dword ptr [esp+88],0x66666666
 mov dword ptr [esp+92],0xc0711266
 ucomisd xmm1,[esp+88]
 jb phase_numeric
 test edi,edi
 jz phase_capacity
 movsd [edi+8],xmm1
 movsd [edi+0x303000],xmm0
 mov [edi+4],ecx
 mov [edi],ebx
 movsd [ebp+88],xmm1
 movsd [ebp+224],xmm0
 mov [ebp+232],ecx
 mov eax,2
 jmp phase_restore
phase_noop:
 # Explicit op 7 may request a fully charged transition without new heat.
 jmp phase_retry_zero
phase_noop_resume:
 movsd xmm1,[edx+8]
 movsd [ebp+88],xmm1
 mov eax,2
 jmp phase_restore
phase_required:
 # Proposal metadata only. No original temperature/latent state is changed.
 # Return threshold, target ID, signed excess energy, direction.
 subsd xmm0,[esi+16]
 cmp ecx,1
 je phase_proposal
 pxor xmm2,xmm2
 subsd xmm2,xmm0
 movapd xmm0,xmm2
phase_proposal:
 jmp phase_ticket_capture
 .fill 3,1,0x90
phase_proposal_resume:
 movsd xmm1,[esi+8]
 movsd [ebp+88],xmm1
 movsd [ebp+224],xmm0
 mov [ebp+232],ecx
 mov eax,9
 jmp phase_restore
phase_numeric:
 mov eax,7
 jmp phase_restore
phase_capacity:
 mov eax,4
 jmp phase_restore
phase_rejected:
 mov eax,5
phase_restore:
 ldmxcsr [esp+64]
 movdqu xmm0,[esp]
 movdqu xmm1,[esp+16]
 movdqu xmm2,[esp+32]
 movdqu xmm3,[esp+48]
 add esp,96
 cmp eax,2
 je visit_ok
 jmp visit_complete
.org 0x1c00
# int phase_register(uint32 from,uint32 to,int direction,const double* params)
# params = {threshold, latent limit, capacity}. Lua validates numeric inputs.
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne phase_register_done
 mov eax,[esp+12]
 test eax,eax
 jz phase_register_done
 cmp eax,65535
 ja phase_register_done
 mov edx,[esp+16]
 test edx,edx
 jz phase_register_done
 cmp edx,65535
 ja phase_register_done
 cmp eax,edx
 je phase_register_done
 shl eax,6
 lea ecx,[ebp+eax+0x504000]
 cmp dword ptr [esp+20],1
 je phase_register_slot
 cmp dword ptr [esp+20],-1
 jne phase_register_done
 add ecx,32
phase_register_slot:
 cmp dword ptr [ecx],0
 jne phase_register_done
 mov eax,[esp+24]
 push esi
 mov esi,ecx
 cmp dword ptr [esp+24],1
 jne phase_register_other_heat
 add esi,32
 jmp phase_register_other
phase_register_other_heat:
 sub esi,32
phase_register_other:
 cmp dword ptr [esi],0
 je phase_register_copy
 # If both directional rules exist, their source capacity must match.
 push edx
 mov edx,[eax+16]
 cmp edx,[esi+24]
 jne phase_register_mismatch
 mov edx,[eax+20]
 cmp edx,[esi+28]
 jne phase_register_mismatch
 pop edx
 jmp phase_register_copy
phase_register_mismatch:
 pop edx
 pop esi
 jmp phase_register_done
phase_register_copy:
 mov esi,[eax]
 mov [ecx+8],esi
 mov esi,[eax+4]
 mov [ecx+12],esi
 mov esi,[eax+8]
 mov [ecx+16],esi
 mov esi,[eax+12]
 mov [ecx+20],esi
 mov esi,[eax+16]
 mov [ecx+24],esi
 mov esi,[eax+20]
 mov [ecx+28],esi
 pop esi
 mov [ecx],edx
 mov ebx,1
phase_register_done:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x1d00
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
 jmp material_ticket_dispatch
material_visit_resume:
 mov [ebp+200],eax
 cmp dword ptr [ebp+76],7
 je phase_visit
 cmp dword ptr [ebp+76],8
 je phase_visit
 cmp dword ptr [ebp+76],6
 je scan_material
 cmp dword ptr [ebp+76],4
 jne material_visit_continue
 push eax
 call phase_managed
 test eax,eax
 pop eax
 jne material_visit_reject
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
 jmp submit_ticket_clear
 .fill 5,1,0x90
submit_filter_resume:
 mov eax,[esp+64]
 mov [ebp+236],eax
 mov eax,[esp+68]
 mov [ebp+240],eax
 mov dword ptr [ebp+200],0
 mov dword ptr [ebp+224],0
 mov dword ptr [ebp+228],0
 mov dword ptr [ebp+232],0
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
 mov eax,[ebp+224]
 mov [edx+52],eax
 mov eax,[ebp+228]
 mov [edx+56],eax
 mov eax,[ebp+232]
 mov [edx+60],eax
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
 mov [ebp+esi*4+0x470],eax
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
.org 0x1f00
# Capture only the current side record and identity; never dereference a retained cell.
phase_ticket_capture:
 mov [ebp+152],ebx
 mov [ebp+0x440],edx
 mov eax,[edx+4]
 mov [ebp+0x444],eax
 mov eax,[edx+8]
 mov [ebp+0x448],eax
 mov eax,[edx+12]
 mov [ebp+0x44c],eax
 cmp dword ptr [ebp+0x444],0
 je ticket_capture_done
 mov eax,[edx+0x303000]
 mov [ebp+0x450],eax
 mov eax,[edx+0x303004]
 mov [ebp+0x454],eax
ticket_capture_done:
 mov eax,[esi]
 mov [ebp+196],eax
 jmp phase_proposal_resume
.org 0x1f80
material_ticket_dispatch:
 call material_id
 cmp dword ptr [ebp+76],9
 je phase_ticket_check
 jmp material_visit_resume
submit_ticket_clear:
 mov dword ptr [ebp+152],0
 mov eax,[esp+60]
 mov [ebp+204],eax
 jmp submit_filter_resume
.org 0x2000
# Run under existing visit lock; compare identity and exact side state at the same coordinates.
phase_ticket_check:
 cmp eax,[ebp+204]
 jne ticket_stale
 cmp [ebp+152],ebx
 jne ticket_stale
 mov eax,ebx
 call pair_find
 test edx,edx
 jnz ticket_record
 call profile
 test edx,edx
 jz ticket_stale
ticket_record:
 cmp edx,[ebp+0x440]
 jne ticket_stale
 mov eax,[edx+4]
 cmp eax,[ebp+0x444]
 jne ticket_stale
 mov ecx,[edx+8]
 cmp ecx,[ebp+0x448]
 jne ticket_stale
 mov ecx,[edx+12]
 cmp ecx,[ebp+0x44c]
 jne ticket_stale
 test eax,eax
 jz ticket_valid
 mov ecx,[edx+0x303000]
 cmp ecx,[ebp+0x450]
 jne ticket_stale
 mov ecx,[edx+0x303004]
 cmp ecx,[ebp+0x454]
 jne ticket_stale
ticket_valid:
 jmp gas_gate
 .fill 5,1,0x90
ticket_stale:
 inc dword ptr [ebp+116]
 mov eax,11
ticket_finish:
 mov dword ptr [ebp+152],0
 jmp visit_complete
.org 0x2100
revalidate_submit:
 xor edx,edx
 jmp ticket_submit_shared
.org 0x2200
# Same-class gas transition only. Current visit, side lock already held.
gas_gate:
 jmp cross_gate
 .fill 4,1,0x90
gas_revalidate:
 inc dword ptr [ebp+108]
 mov eax,10
 jmp ticket_finish
gas_check:
 cmp dword ptr [ebx],0x33445503
 jne gas_unsupported
 # Verify the current slot from the native scan, and the cell's coordinates.
 mov eax,[esp+8]
 sub eax,[esp+4]
 cmp [eax],ebx
 jne gas_stale
 mov eax,[ebx+0x20]
 cmp eax,[ebp+80]
 jne gas_stale
 mov eax,[ebx+0x24]
 cmp eax,[ebp+84]
 jne gas_stale
 # Saved EDI in pushad is the current native worker, not a retained pointer.
 mov eax,[esp+12]
 cmp dword ptr [eax],0x33445505
 jne gas_unsupported
 mov eax,[eax+0x458]
 test eax,eax
 jz gas_unsupported
 cmp dword ptr [eax],0x33445506
 jne gas_unsupported
 mov eax,[eax+0x53c]
 test eax,eax
 jz gas_unsupported
 # Container +24 count, +18 array. Match both IDs and source pointer.
 mov ecx,[ebp+204]
 cmp ecx,[eax+0x24]
 jae gas_unsupported
 imul ecx,ecx,0x290
 add ecx,[eax+0x18]
 cmp ecx,[ebx+0x14]
 jne gas_stale
 cmp dword ptr [ecx+0x38],2
 jne gas_unsupported
 mov esi,[ebp+196]
 test esi,esi
 jz gas_unsupported
 cmp esi,[eax+0x24]
 jae gas_unsupported
 imul esi,esi,0x290
 add esi,[eax+0x18]
 cmp dword ptr [esi+0x38],2
 jne gas_unsupported
 mov eax,[esi+0x30]
 cmp eax,[ebp+196]
 jne gas_unsupported
 # Restrict constructor-dependent lifetime/flags and combustion properties.
 mov eax,[ecx+0x154]
 cmp eax,[esi+0x154]
 jne gas_unsupported
 mov eax,[ecx+0x158]
 cmp eax,[esi+0x158]
 jne gas_unsupported
 mov eax,[ecx+0x8c]
 cmp eax,[esi+0x8c]
 jne gas_unsupported
 mov eax,[ecx+0x9c]
 cmp eax,[esi+0x9c]
 jne gas_unsupported
 # Reserve an existing or free record without changing anything yet.
 mov eax,ebx
 call bucket
 xor edi,edi
 mov ecx,8
gas_find:
 cmp [edx],ebx
 je gas_existing
 cmp dword ptr [edx],0
 jne gas_next
 test edi,edi
 cmovz edi,edx
gas_next:
 add edx,16
 loop gas_find
 test edi,edi
 jz gas_capacity
 jmp gas_calculate
gas_existing:
 mov edi,edx
gas_calculate:
 # Validate destination capacity and sensible destination temperature.
 sub esp,48
 movdqu [esp],xmm0
 movdqu [esp+16],xmm1
 stmxcsr [esp+32]
 mov dword ptr [esp+36],0x1f80
 ldmxcsr [esp+36]
 movsd xmm0,[ebp+0x460]
 pxor xmm1,xmm1
 ucomisd xmm0,xmm1
 jbe gas_numeric_simd
 mov eax,[ebp+0x464]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je gas_numeric_simd
 # Match the declared capacity against any destination phase rule.
 mov eax,[ebp+196]
 shl eax,6
 lea edx,[ebp+eax+0x504000]
 cmp dword ptr [edx],0
 je gas_capacity_cool
 ucomisd xmm0,[edx+24]
 jne gas_numeric_simd
gas_capacity_cool:
 cmp dword ptr [edx+32],0
 je gas_temperature
 ucomisd xmm0,[edx+56]
 jne gas_numeric_simd
gas_temperature:
 movsd xmm1,[ebp+224]
 divsd xmm1,xmm0
 addsd xmm1,[ebp+88]
 movsd [esp+40],xmm1
 mov eax,[esp+44]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je gas_numeric_simd
 mov dword ptr [esp+40],0x66666666
 mov dword ptr [esp+44],0xc0711266
 ucomisd xmm1,[esp+40]
 jb gas_numeric_simd
 # Do not skip another transition in the same direction.
 cmp dword ptr [ebp+232],1
 jne gas_cool_limit
 cmp dword ptr [edx],0
 je gas_commit
 ucomisd xmm1,[edx+8]
 ja gas_reject_simd
 jmp gas_commit
gas_cool_limit:
 cmp dword ptr [ebp+232],-1
 jne gas_reject_simd
 cmp dword ptr [edx+32],0
 je gas_commit
 ucomisd xmm1,[edx+40]
 jb gas_reject_simd
gas_commit:
 # Equivalent to the verified gas virtual setter 0x4ac0c0: one material store.
 # No constructors, deletion, allocation or calls into the game under this lock.
 mov [ebx+0x14],esi
 movsd [edi+8],xmm1
 mov dword ptr [edi+4],0
 mov [edi],ebx
 movsd [ebp+88],xmm1
 mov dword ptr [ebp+224],0
 mov dword ptr [ebp+228],0
 mov dword ptr [ebp+232],0
 inc dword ptr [ebp+108]
 mov eax,12
 jmp gas_restore
gas_numeric_simd:
 inc dword ptr [ebp+128]
 mov eax,7
 jmp gas_restore
gas_reject_simd:
 inc dword ptr [ebp+116]
 mov eax,5
gas_restore:
 ldmxcsr [esp+32]
 movdqu xmm0,[esp]
 movdqu xmm1,[esp+16]
 add esp,48
 jmp ticket_finish
gas_stale:
 inc dword ptr [ebp+116]
 mov eax,11
 jmp ticket_finish
gas_capacity:
 inc dword ptr [ebp+112]
 mov eax,4
 jmp ticket_finish
gas_unsupported:
 inc dword ptr [ebp+116]
 mov eax,5
 jmp ticket_finish
.org 0x2500
# int gas_submit(uint32 capacity_lo,uint32 capacity_hi)
 mov edx,1
 jmp ticket_submit_shared
.org 0x2510
ticket_submit_shared:
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne ticket_submit_done
 cmp dword ptr [ebp+76],7
 je ticket_submit_check
 cmp dword ptr [ebp+76],8
 jne ticket_submit_done
ticket_submit_check:
 cmp dword ptr [ebp+152],0
 je ticket_submit_done
 mov [ebp+0x458],edx
 test edx,edx
 jz ticket_submit_publish
 mov eax,[esp+12]
 mov [ebp+0x460],eax
 mov eax,[esp+16]
 mov [ebp+0x464],eax
ticket_submit_publish:
 mov dword ptr [ebp+76],9
 mov dword ptr [ebp+104],1
 mov dword ptr [ebp+108],0
 mov dword ptr [ebp+112],0
 mov dword ptr [ebp+116],0
 mov dword ptr [ebp+128],0
 mov dword ptr [ebp+256],0
 mov dword ptr [ebp+72],1
 mov ebx,1
ticket_submit_done:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x2600
# Mode 2: read-only cross-class eligibility, not a conversion authorization.
cross_gate:
 cmp dword ptr [ebp+0x458],1
 je gas_check
 cmp dword ptr [ebp+0x458],2
 je cross_visit
 cmp dword ptr [ebp+0x458],3
 je cross_visit
 cmp dword ptr [ebp+0x458],5
 jne gas_revalidate
cross_visit:
 # Verify the current scan slot before inspecting the object.
 mov eax,[esp+8]
 sub eax,[esp+4]
 cmp [eax],ebx
 jne gas_stale
 mov eax,[ebx]
 cmp eax,0x33445502
 je cross_liquid
 cmp eax,0x33445503
 jne solid_preflight_visit
 mov eax,[ebx+0x20]
 cmp eax,[ebp+80]
 jne gas_stale
 mov eax,[ebx+0x24]
 cmp eax,[ebp+84]
 jne gas_stale
 mov edi,2
 jmp cross_world
cross_liquid:
 mov eax,[ebx+0x18]
 cmp eax,[ebp+80]
 jne gas_stale
 mov eax,[ebx+0x1c]
 cmp eax,[ebp+84]
 jne gas_stale
 # Exclude associated liquid objects requiring separate cleanup.
 cmp dword ptr [ebx+0x3c],0
 jne gas_unsupported
 mov edi,1
cross_world:
 mov eax,[esp+12]
 cmp dword ptr [eax],0x33445505
 jne gas_unsupported
 mov eax,[eax+0x458]
 test eax,eax
 jz gas_unsupported
 cmp dword ptr [eax],0x33445506
 jne gas_unsupported
 mov eax,[eax+0x53c]
 test eax,eax
 jz gas_unsupported
 mov ecx,[ebp+204]
 cmp ecx,[eax+0x24]
 jae gas_unsupported
 imul ecx,ecx,0x290
 add ecx,[eax+0x18]
 cmp ecx,[ebx+0x14]
 jne gas_stale
 cmp [ecx+0x38],edi
 jne gas_unsupported
 mov esi,[ebp+196]
 test esi,esi
 jz gas_unsupported
 cmp esi,[eax+0x24]
 jae gas_unsupported
 imul esi,esi,0x290
 add esi,[eax+0x18]
 mov eax,[esi+0x30]
 cmp eax,[ebp+196]
 jne gas_unsupported
 cmp dword ptr [ebp+0x458],5
 jne cross_opposite
 cmp edi,2
 jne cross_opposite
 cmp dword ptr [esi+0x38],2
 je gas_check
cross_opposite:
 cmp dword ptr [ecx+0x204],0
 jne gas_unsupported
 mov eax,edi
 xor eax,3
 cmp [esi+0x38],eax
 jne gas_unsupported
 # Exclude conditional factory branch that can reject by sampled color.
 cmp byte ptr [esi+0x8c],0
 jne gas_unsupported
 # Return only classes, no object pointers and no writes to the grid.
 mov [ebp+144],edi
 mov [ebp+148],eax
 cmp dword ptr [ebp+0x458],2
 je cross_preflight_done
 mov eax,[esp+12]
 mov eax,[eax+0x458]
 mov [ebp+0x468],eax
 mov dword ptr [ebp+0x458],4
 jmp visit_release
cross_preflight_done:
 inc dword ptr [ebp+108]
 mov eax,13
 jmp ticket_finish
.org 0x2800
# int cross_submit(uint32 unused_lo,uint32 unused_hi)
 mov edx,2
 jmp ticket_submit_shared
.org 0x2840
# Mode 3 validates during a normal visit, then mode 4 is owned by world update.
 mov edx,3
 jmp ticket_submit_shared
.org 0x2860
 mov edx,5
 jmp ticket_submit_shared
.org 0x2880
# World update after consolidation, before the next physics job is scheduled.
world_phase:
 pushfd
 cmp dword ptr [0x11223346],1
 jne world_resume
 pushad
 mov ebp,0x11223344
 cmp dword ptr [ebp+76],9
 jne world_saved
 cmp dword ptr [ebp+0x458],4
 jne world_saved
 mov esi,edi
 cmp esi,[ebp+0x468]
 jne world_saved
 mov ebx,esp
 and esp,-16
 sub esp,512
 fxsave [esp]
 call solid_preflight_dispatch
 fxrstor [esp]
 mov esp,ebx
world_saved:
 popad
world_resume:
 popfd
 mov ecx,[edi+0x530]
 .byte 0xe9
 .long 0x5566770d
.org 0x2900
# Fresh slot, current world in ESI. No retained slot is dereferenced.
# Returns EAX slot or zero, clobbers ECX, EDX, EDI.
cross_slot:
 xor eax,eax
 cmp dword ptr [esi],0x33445506
 jne slot_done
 cmp dword ptr [esi+0x4f8],0
 jne slot_done
 mov ecx,[ebp+80]
 mov edx,[ebp+84]
 cmp ecx,[esi+0x520]
 jl slot_done
 cmp ecx,[esi+0x528]
 jge slot_done
 cmp edx,[esi+0x524]
 jl slot_done
 cmp edx,[esi+0x52c]
 jge slot_done
 mov edi,ecx
 sar edi,9
 sub edi,256
 and edi,511
 mov eax,edx
 sar eax,9
 sub eax,256
 and eax,511
 shl eax,9
 add eax,edi
 mov edi,[esi+0x508]
 test edi,edi
 jz slot_missing
 mov eax,[edi+eax*4]
 test eax,eax
 jz slot_done
 mov eax,[eax]
 test eax,eax
 jz slot_done
 and ecx,511
 and edx,511
 shl edx,9
 add edx,ecx
 lea eax,[eax+edx*4]
 ret
slot_missing:
 xor eax,eax
slot_done:
 ret
# Side lock held. Revalidate material/identity/state/class; EDI destination.
cross_validate:
 cmp dword ptr [ebp+72],1
 jne cv_fail
 cmp dword ptr [ebp+76],9
 jne cv_fail
 cmp dword ptr [ebp+0x458],4
 jne cv_fail
 cmp esi,[ebp+0x468]
 jne cv_fail
 call cross_slot
 test eax,eax
 jz cv_fail
 mov ebx,[eax]
 test ebx,ebx
 jz cv_fail
 cmp ebx,[ebp+152]
 jne cv_fail
 mov eax,[ebx]
 cmp eax,0x33445502
 je cv_liquid
 cmp eax,0x33445503
 jne cv_fail
 mov eax,[ebx+0x20]
 cmp eax,[ebp+80]
 jne cv_fail
 mov eax,[ebx+0x24]
 cmp eax,[ebp+84]
 jne cv_fail
 mov edi,2
 jmp cv_class
cv_liquid:
 mov eax,[ebx+0x18]
 cmp eax,[ebp+80]
 jne cv_fail
 mov eax,[ebx+0x1c]
 cmp eax,[ebp+84]
 jne cv_fail
 cmp dword ptr [ebx+0x3c],0
 jne cv_fail
 mov edi,1
cv_class:
 cmp edi,[ebp+144]
 jne cv_fail
 mov eax,[esi+0x53c]
 test eax,eax
 jz cv_fail
 mov ecx,[ebp+204]
 cmp ecx,[eax+0x24]
 jae cv_fail
 imul ecx,ecx,0x290
 add ecx,[eax+0x18]
 cmp ecx,[ebx+0x14]
 jne cv_fail
 cmp [ecx+0x38],edi
 jne cv_fail
 mov edx,[ecx+0x30]
 cmp edx,[ebp+204]
 jne cv_fail
 cmp dword ptr [ecx+0x204],0
 jne cv_fail
 mov edx,[ebp+196]
 test edx,edx
 jz cv_fail
 cmp edx,[eax+0x24]
 jae cv_fail
 imul edx,edx,0x290
 add edx,[eax+0x18]
 mov eax,edi
 xor eax,3
 cmp eax,[ebp+148]
 jne cv_fail
 cmp [edx+0x38],eax
 jne cv_fail
 mov eax,[edx+0x30]
 cmp eax,[ebp+196]
 jne cv_fail
 cmp byte ptr [edx+0x8c],0
 jne cv_fail
 mov edi,edx
 mov eax,ebx
 call pair_find
 test edx,edx
 jnz cv_record
 call profile
 test edx,edx
 jz cv_fail
cv_record:
 cmp edx,[ebp+0x440]
 jne cv_fail
 mov eax,[edx+4]
 cmp eax,[ebp+0x444]
 jne cv_fail
 mov ecx,[edx+8]
 cmp ecx,[ebp+0x448]
 jne cv_fail
 mov ecx,[edx+12]
 cmp ecx,[ebp+0x44c]
 jne cv_fail
 test eax,eax
 jz cv_ok
 mov ecx,[edx+0x303000]
 cmp ecx,[ebp+0x450]
 jne cv_fail
 mov ecx,[edx+0x303004]
 cmp ecx,[ebp+0x454]
 jne cv_fail
cv_ok:
 mov eax,1
 ret
cv_fail:
 xor eax,eax
 ret
# Compute Tdest in XMM1; side lock, no world change.
cross_temperature:
 movsd xmm0,[ebp+0x460]
 pxor xmm1,xmm1
 ucomisd xmm0,xmm1
 jbe ct_fail
 mov eax,[ebp+0x464]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je ct_fail
 mov eax,[ebp+196]
 shl eax,6
 lea edx,[ebp+eax+0x504000]
 cmp dword ptr [edx],0
 je ct_cool
 ucomisd xmm0,[edx+24]
 jne ct_fail
ct_cool:
 cmp dword ptr [edx+32],0
 je ct_value
 ucomisd xmm0,[edx+56]
 jne ct_fail
ct_value:
 movsd xmm1,[ebp+224]
 divsd xmm1,xmm0
 addsd xmm1,[ebp+88]
 sub esp,8
 movsd [esp],xmm1
 mov eax,[esp+4]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je ct_stack_fail
 mov dword ptr [esp],0x66666666
 mov dword ptr [esp+4],0xc0711266
 ucomisd xmm1,[esp]
 jb ct_stack_fail
 add esp,8
 cmp dword ptr [ebp+232],1
 jne ct_cool_limit
 cmp dword ptr [edx],0
 je ct_ok
 ucomisd xmm1,[edx+8]
 ja ct_fail
 jmp ct_ok
ct_cool_limit:
 cmp dword ptr [ebp+232],-1
 jne ct_fail
 cmp dword ptr [edx+32],0
 je ct_ok
 ucomisd xmm1,[edx+40]
 jb ct_fail
ct_ok:
 mov eax,1
 ret
ct_stack_fail:
 add esp,8
ct_fail:
 xor eax,eax
 ret
# ESI current world. Preserve caller's EBX stack anchor.
# Only the main-thread owner may submit/cancel/reset (existing exclusive mailbox).
cross_apply:
 push ebx
 push edi
 sub esp,16
 # locals +0 new object, +4 scratch, +8 destination T.
 mov dword ptr [esp],0
 call acquire
 call cross_validate
 test eax,eax
 jz ca_stale
 mov dword ptr [esp+4],0x1f80
 ldmxcsr [esp+4]
 call cross_temperature
 test eax,eax
 jz ca_numeric
 movsd [esp+8],xmm1
 # Destination material EDI still current; constructor reenters lifecycle hooks.
 call release
 push 0
 push edi
 push dword ptr [ebp+84]
 push dword ptr [ebp+80]
 mov ecx,esi
 mov eax,0x66778801
 call eax
 mov [esp],eax
 test eax,eax
 jz ca_alloc_fail
 call acquire
 call cross_validate
 test eax,eax
 jz ca_cleanup_stale
 mov eax,[esp]
 cmp eax,[ebp+152]
 je ca_stale
 cmp [eax+0x14],edi
 jne ca_cleanup_unsupported
 cmp dword ptr [ebp+148],1
 jne ca_new_gas
 cmp dword ptr [eax],0x33445502
 jne ca_cleanup_unsupported
 cmp dword ptr [eax+0x3c],0
 jne ca_cleanup_unsupported
 mov ecx,[eax+0x18]
 cmp ecx,[ebp+80]
 jne ca_cleanup_unsupported
 mov ecx,[eax+0x1c]
 cmp ecx,[ebp+84]
 jne ca_cleanup_unsupported
 jmp ca_reserve
ca_new_gas:
 cmp dword ptr [eax],0x33445503
 jne ca_cleanup_unsupported
 mov ecx,[eax+0x20]
 cmp ecx,[ebp+80]
 jne ca_cleanup_unsupported
 mov ecx,[eax+0x24]
 cmp ecx,[ebp+84]
 jne ca_cleanup_unsupported
ca_reserve:
 # New object is not yet in grid. Reserve the thermal record before insertion.
 mov ebx,eax
 call bucket
 xor edi,edi
 mov ecx,8
ca_find:
 cmp [edx],ebx
 je ca_cleanup_unsupported
 cmp dword ptr [edx],0
 jne ca_next
 test edi,edi
 cmovz edi,edx
ca_next:
 add edx,16
 loop ca_find
 test edi,edi
 jz ca_cleanup_capacity
 movsd xmm1,[esp+8]
 movsd [edi+8],xmm1
 mov dword ptr [edi+4],0
 mov [edi],ebx
 # Native insertion owns the new object, including cleanup on bounds failure.
 # Lock must not be held across old-cell destruction.
 call release
 push 0
 push ebx
 push dword ptr [ebp+84]
 push dword ptr [ebp+80]
 mov ecx,esi
 mov eax,0x66778802
 call eax
 test al,al
 jz ca_insert_fail
 # Same notification as ordinary creation.
 push 1
 push dword ptr [ebp+84]
 push dword ptr [ebp+80]
 mov ecx,esi
 mov eax,[esi]
 call dword ptr [eax+0x14]
 call acquire
 # No old object access after insertion. Confirm destination is current.
 call cross_slot
 test eax,eax
 jz ca_post_fail
 mov ebx,[esp]
 cmp [eax],ebx
 jne ca_post_fail
 mov eax,ebx
 call pair_find
 test edx,edx
 jz ca_post_fail
 mov eax,[esp+8]
 mov [ebp+88],eax
 mov eax,[esp+12]
 mov [ebp+92],eax
 mov dword ptr [ebp+224],0
 mov dword ptr [ebp+228],0
 mov dword ptr [ebp+232],0
 inc dword ptr [ebp+108]
 mov eax,12
 jmp ca_finish
ca_cleanup_stale:
 mov edi,11
 jmp ca_cleanup
ca_cleanup_capacity:
 mov edi,4
 jmp ca_cleanup
ca_cleanup_unsupported:
 mov edi,5
ca_cleanup:
 # Free only the still-uninserted factory object, using native cleanup contract.
 call release
 mov ebx,[esp]
 mov ecx,ebx
 mov eax,[ebx]
 call dword ptr [eax+0x9c]
 mov ecx,ebx
 mov eax,[ebx]
 push 1
 call dword ptr [eax]
 call acquire
 mov eax,edi
 jmp ca_finish
ca_alloc_fail:
 call acquire
 mov eax,4
 jmp ca_finish
ca_insert_fail:
 call acquire
 mov eax,5
 jmp ca_finish
ca_post_fail:
 # Insertion reported success; do not retry energy or destroy any object.
 mov eax,14
 jmp ca_finish
ca_stale:
 mov eax,11
 jmp ca_finish
ca_numeric:
 mov eax,7
ca_finish:
 jmp v19_ca_finish
 .fill 5,1,0x90
v19_ca_resume:
 mov dword ptr [ebp+0x458],0
 mov dword ptr [ebp+0x468],0
 mov dword ptr [ebp+104],0
 mov [ebp+72],eax
 call release
 add esp,16
 pop edi
 pop ebx
 ret
.org 0x3400
# Phase-aware pair exchange. Mixed contacts require registered capacities.
# All computation takes place in scratch; a bounded backoff reduces oversized Q.
phase_pair_compute:
 mov dword ptr [ebp+0x478],0
 mov eax,[ebp+0x470]
 call phase_managed
 mov ebx,eax
 mov eax,[ebp+0x474]
 call phase_managed
 test ebx,ebx
 jnz pp_first_managed
 test eax,eax
 jnz pp_first_managed
 jmp pair_compute
pp_first_managed:
 call pp_check_ids
 test eax,eax
 jz pp_unsupported
 mov eax,[ebp+204]
 cmp eax,[ebp+0x470]
 jne pp_unsupported
 mov eax,[ebp+208]
 cmp eax,[ebp+0x474]
 jne pp_unsupported
 # Verify both capacities and derive a single signed exchange Q.
 push ebx
 push esi
 push edi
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
 mov eax,[ebp+0x470]
 call pp_capacity
 test eax,eax
 jz pp_bad
 movsd xmm0,[eax]
 mulsd xmm0,[ebp+168]
 mov eax,[ebp+0x474]
 call pp_capacity
 test eax,eax
 jz pp_bad
 movsd xmm1,[eax]
 mulsd xmm1,[ebp+176]
 # The two effective conductance weights must agree within relative 1e-12.
 # Check finite nonnegative weights, allowing both exactly zero.
 movsd [esp+104],xmm0
 mov eax,[esp+108]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pp_bad
 movsd [esp+104],xmm1
 mov eax,[esp+108]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pp_bad
 pxor xmm2,xmm2
 ucomisd xmm0,xmm2
 jb pp_bad
 ucomisd xmm1,xmm2
 jb pp_bad
 movapd xmm3,xmm0
 maxsd xmm3,xmm1
 movapd xmm4,xmm0
 minsd xmm4,xmm1
 ucomisd xmm3,xmm2
 je pp_zero
 # ratio of smaller to larger must be >= 1 - 1e-12.
 divsd xmm4,xmm3
 mov dword ptr [esp+104],0xffffdcd1
 mov dword ptr [esp+108],0x3fefffff
 ucomisd xmm4,[esp+104]
 jb pp_bad
 # Q = (Tb - Ta) * effective weight. Use same Q for both sides.
 movsd xmm0,[edi+8]
 subsd xmm0,[esi+8]
 mulsd xmm0,xmm3
 movsd [esp+112],xmm0
 mov eax,[esp+116]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pp_bad
 ucomisd xmm0,xmm2
 je pp_zero
 mov dword ptr [esp+120],8
pp_attempt:
 jmp v19_attempt_reset
 .fill 15,1,0x90
v19_attempt_resume:
 # Restore scratch temperatures before retrying. Actual records stay untouched.
 lea esi,[ebp+0x400]
 lea edi,[ebp+0x410]
 mov eax,[esi+4]
 movsd xmm1,[eax+8]
 movsd [esi+8],xmm1
 mov eax,[edi+4]
 movsd xmm1,[eax+8]
 movsd [edi+8],xmm1
 movsd xmm0,[esp+112]
 mov eax,[ebp+0x470]
 call pp_advance
 cmp eax,2
 jne pp_maybe_reduce
 # Second cell receives the negative of the exact same computed Q.
 movsd xmm0,[esp+112]
 pxor xmm1,xmm1
 subsd xmm1,xmm0
 movapd xmm0,xmm1
 lea esi,[ebp+0x410]
 mov eax,[ebp+0x474]
 call pp_advance
 cmp eax,2
 jne pp_maybe_reduce
 mov dword ptr [ebp+0x478],1
 movsd xmm0,[ebp+0x408]
 movsd [ebp+88],xmm0
 movsd xmm0,[ebp+0x418]
 movsd [ebp+144],xmm0
 mov eax,2
 jmp pp_restore
pp_maybe_reduce:
 # Only phase boundary rejections get retried; numeric/capacity errors do not.
 jmp v19_reduce_gate
v19_reduce_resume:
 cmp dword ptr [esp+120],0
 je pp_restore
 dec dword ptr [esp+120]
 mov dword ptr [esp+104],0
 mov dword ptr [esp+108],0x3fe00000
 movsd xmm0,[esp+112]
 mulsd xmm0,[esp+104]
 pxor xmm1,xmm1
 ucomisd xmm0,xmm1
 je pp_restore
 movsd [esp+112],xmm0
 jmp pp_attempt
pp_zero:
 # No energy transfer: keep both original scratch temperatures and latent state.
 movsd xmm0,[esi+8]
 movsd [ebp+88],xmm0
 movsd xmm0,[edi+8]
 movsd [ebp+144],xmm0
 mov eax,2
 jmp pp_restore
pp_bad:
 mov eax,7
pp_restore:
 ldmxcsr [esp+96]
 movdqu xmm0,[esp]
 movdqu xmm1,[esp+16]
 movdqu xmm2,[esp+32]
 movdqu xmm3,[esp+48]
 movdqu xmm4,[esp+64]
 movdqu xmm5,[esp+80]
 add esp,128
 pop edi
 pop esi
 pop ebx
 ret
pp_unsupported:
 mov eax,5
 ret
# EAX material ID => EAX pointer to canonical C double or zero.
# For legacy phase registration allow rule C; reject discrepancies.
pp_capacity:
 test eax,eax
 jz pp_cap_missing
 lea edx,[ebp+eax*8+0x904000]
 shl eax,6
 lea ecx,[ebp+eax+0x504000]
 cmp dword ptr [ecx],0
 jne pp_cap_rule
 add ecx,32
 cmp dword ptr [ecx],0
 jne pp_cap_rule
 mov eax,[edx]
 or eax,[edx+4]
 jz pp_cap_missing
 mov eax,edx
 ret
pp_cap_rule:
 mov eax,[edx]
 or eax,[edx+4]
 jz pp_cap_legacy
 mov eax,[edx]
 cmp eax,[ecx+24]
 jne pp_cap_missing
 mov eax,[edx+4]
 cmp eax,[ecx+28]
 jne pp_cap_missing
 mov eax,edx
 ret
pp_cap_legacy:
 lea eax,[ecx+24]
 ret
pp_cap_missing:
 xor eax,eax
 ret
# EAX material ID, ESI scratch record, XMM0 signed Q. Return status;
# write scratch temperature, direction and latent only on success.
pp_advance:
 push edi
 push ebx
 sub esp,16
 movsd [esp],xmm0
 mov edx,eax
 shl eax,6
 lea edi,[ebp+eax+0x504000]
 cmp dword ptr [edi],0
 jne pp_advance_phase
 cmp dword ptr [edi+32],0
 jne pp_advance_phase
 # Ordinary material: requires a registered capacity and no latent state.
 mov eax,edx
 call pp_capacity
 test eax,eax
 jz pp_advance_bad
 mov edx,[esi+4]
 cmp dword ptr [edx+4],0
 jne pp_advance_bad
 movsd xmm1,[esp]
 divsd xmm1,[eax]
 addsd xmm1,[edx+8]
 pxor xmm2,xmm2
 xor ebx,ebx
 jmp pp_validate
pp_advance_phase:
 mov edx,[esi+4]
 mov ebx,[edx+4]
 cmp ebx,0
 jne pp_active
 mov ebx,1
 test dword ptr [esp+4],0x80000000
 jz pp_choose
 mov ebx,-1
 jmp pp_choose
pp_active:
 cmp ebx,1
 je pp_choose
 cmp ebx,-1
 jne pp_advance_bad
pp_choose:
 cmp ebx,1
 je pp_rule
 add edi,32
pp_rule:
 cmp dword ptr [edi],0
 jne pp_has_rule
 # No rule in this direction, but known C from opposite rule.
 cmp dword ptr [edx+4],0
 jne pp_advance_bad
 mov eax,edi
 cmp ebx,1
 jne pp_other_heat
 add eax,32
 jmp pp_other
pp_other_heat:
 sub eax,32
pp_other:
 cmp dword ptr [eax],0
 je pp_advance_bad
 movsd xmm1,[esp]
 divsd xmm1,[eax+24]
 addsd xmm1,[edx+8]
 pxor xmm2,xmm2
 xor ebx,ebx
 jmp pp_validate
pp_has_rule:
 movsd xmm3,[edx+8]
 subsd xmm3,[edi+8]
 mulsd xmm3,[edi+24]
 addsd xmm3,[esp]
 cmp ebx,1
 je pp_progress
 pxor xmm2,xmm2
 subsd xmm2,xmm3
 movapd xmm3,xmm2
pp_progress:
 cmp dword ptr [edx+4],0
 je pp_available
 addsd xmm3,[edx+0x303000]
pp_available:
 movsd [esp+8],xmm3
 mov eax,[esp+12]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pp_advance_bad
 pxor xmm2,xmm2
 ucomisd xmm3,xmm2
 jb pp_sensible
 ucomisd xmm3,[edi+16]
 jae pp_try_convert
 movsd xmm1,[edi+8]
 movapd xmm2,xmm3
 pxor xmm3,xmm3
 ucomisd xmm2,xmm3
 jne pp_validate
 xor ebx,ebx
 jmp pp_validate
pp_sensible:
 divsd xmm3,[edi+24]
 movsd xmm1,[edi+8]
 cmp ebx,1
 jne pp_sensible_cool
 addsd xmm1,xmm3
 jmp pp_reverse
pp_sensible_cool:
 subsd xmm1,xmm3
pp_reverse:
 # Reject a reversal that crosses the other threshold within this step.
 cmp dword ptr [edx+4],0
 je pp_sensible_done
 cmp ebx,1
 jne pp_reverse_heat
 cmp dword ptr [edi+32],0
 je pp_sensible_done
 ucomisd xmm1,[edi+40]
 jbe pp_transition
 jmp pp_sensible_done
pp_reverse_heat:
 cmp dword ptr [edi-32],0
 je pp_sensible_done
 ucomisd xmm1,[edi-24]
 jae pp_transition
pp_sensible_done:
 pxor xmm2,xmm2
 xor ebx,ebx
pp_validate:
 movsd [esp+8],xmm1
 mov eax,[esp+12]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pp_advance_bad
 mov dword ptr [esp+8],0x66666666
 mov dword ptr [esp+12],0xc0711266
 ucomisd xmm1,[esp+8]
 jb pp_advance_bad
 movsd [esi+8],xmm1
 mov [esi+0x80],ebx
 movsd [esi+0x88],xmm2
 mov eax,2
 jmp pp_advance_done
pp_try_convert:
 call v19_convert
 jmp pp_advance_done
pp_transition:
 # No partial pair commit if either side requires conversion.
 mov eax,5
 jmp pp_advance_done
pp_advance_bad:
 mov eax,7
pp_advance_done:
 add esp,16
 pop ebx
 pop edi
 ret
phase_pair_reserve:
 cmp dword ptr [ebp+0x478],1
 je v6_changed
 jmp v6_reserve
phase_pair_write:
 cmp dword ptr [ebp+0x478],1
 jne v6_write
 mov eax,[esi+0xa0]
 test eax,eax
 jz pp_write_thermal
 mov ecx,[esi]
 mov [ecx+0x14],eax
pp_write_thermal:
 mov eax,[esi+8]
 mov [edx+8],eax
 mov eax,[esi+12]
 mov [edx+12],eax
 mov eax,[esi+0x80]
 mov [edx+4],eax
 mov eax,[esi+0x88]
 mov [edx+0x303000],eax
 mov eax,[esi+0x8c]
 mov [edx+0x303004],eax
 mov eax,[esi]
 mov [edx],eax
 ret
 .org 0x3b00
# int capacity_register(uint32 id,uint32 lo,uint32 hi)
# Immutable per world; same-value registration is idempotent.
capacity_register:
 push ebp
 push ebx
 mov ebp,0x11223344
 call acquire
 xor ebx,ebx
 cmp dword ptr [ebp+72],0
 jne cr_done
 mov eax,[esp+12]
 test eax,eax
 jz cr_done
 cmp eax,65535
 ja cr_done
 mov edx,[esp+20]
 test edx,0x80000000
 jnz cr_done
 mov ecx,edx
 and ecx,0x7ff00000
 cmp ecx,0x7ff00000
 je cr_done
 mov ecx,[esp+16]
 or ecx,edx
 jz cr_done
 lea ecx,[ebp+eax*8+0x904000]
 mov eax,[ecx]
 or eax,[ecx+4]
 jz cr_new
 mov eax,[esp+16]
 cmp eax,[ecx]
 jne cr_done
 cmp edx,[ecx+4]
 jne cr_done
 jmp cr_ok
cr_new:
 mov eax,[esp+16]
 mov [ecx],eax
 mov [ecx+4],edx
cr_ok:
 mov ebx,1
cr_done:
 call release
 mov eax,ebx
 pop ebx
 pop ebp
 ret
.org 0x3c00
# V18: optional same-class phase conversion during joint pair commit.
# ID 0 of the capacity table is reserved for the opt-in (cleared by reset).
# This is not a cross-class replacement and never calls constructors/destructors.
.org 0x3c00
# int pair_gas_enable(int enabled), called only at world initialization.
 push ebp
 mov ebp,0x11223344
 call acquire
 xor eax,eax
 cmp dword ptr [ebp+72],0
 jne pg_enable_done
 mov edx,[esp+8]
 cmp edx,1
 ja pg_enable_done
 mov [ebp+0x904000],edx
 mov eax,1
pg_enable_done:
 call release
 pop ebp
 ret
# Both cells were freshly located in the same native scan under the side lock.
# Recheck observed material IDs rather than trusting the first visit's sample.
pp_check_ids:
 mov eax,[esi]
 mov eax,[eax+0x14]
 test eax,eax
 jz pg_ids_fail
 mov eax,[eax+0x30]
 cmp eax,[ebp+0x470]
 jne pg_ids_fail
 mov eax,[edi]
 mov eax,[eax+0x14]
 test eax,eax
 jz pg_ids_fail
 mov eax,[eax+0x30]
 cmp eax,[ebp+0x474]
 jne pg_ids_fail
 mov eax,1
 ret
pg_ids_fail:
 xor eax,eax
 ret
# EDI active rule, EBX sign, ESI scratch, XMM3 available signed-direction energy.
# Return 2 with scratch result and material pointer or 5/7 with no world writes.
pp_convert_gas:
 cmp dword ptr [ebp+0x904000],1
 jne pg_reject_direct
 push ebx
 push edi
 sub esp,24
 mov [esp],edi
 mov [esp+4],ebx
 mov eax,[esi]
 mov [esp+12],eax
 cmp dword ptr [eax],0x33445503
 jne pg_reject
 mov ecx,[ebp+80]
 mov edx,[ebp+84]
 lea edi,[ebp+0x400]
 cmp esi,edi
 je pg_coords
 cmp dword ptr [ebp+196],1
 je pg_y
 inc ecx
 jmp pg_coords
pg_y:
 inc edx
pg_coords:
 cmp [eax+0x20],ecx
 jne pg_reject
 cmp [eax+0x24],edx
 jne pg_reject
 # Resolve the current world's material container from the same worker.
 mov eax,[ebp+160]
 test eax,eax
 jz pg_reject
 cmp dword ptr [eax],0x33445505
 jne pg_reject
 mov eax,[eax+0x458]
 test eax,eax
 jz pg_reject
 cmp dword ptr [eax],0x33445506
 jne pg_reject
 mov eax,[eax+0x53c]
 test eax,eax
 jz pg_reject
 mov ecx,[ebp+0x470]
 lea edx,[ebp+0x400]
 cmp esi,edx
 je pg_source_id
 mov ecx,[ebp+0x474]
pg_source_id:
 test ecx,ecx
 jz pg_reject
 cmp ecx,[eax+0x24]
 jae pg_reject
 imul ebx,ecx,0x290
 add ebx,[eax+0x18]
 mov edx,[esp+12]
 cmp [edx+0x14],ebx
 jne pg_reject
 cmp [ebx+0x30],ecx
 jne pg_reject
 cmp dword ptr [ebx+0x38],2
 jne pg_reject
 mov edi,[esp]
 mov ecx,[edi]
 test ecx,ecx
 jz pg_reject
 cmp ecx,[eax+0x24]
 jae pg_reject
 imul edi,ecx,0x290
 add edi,[eax+0x18]
 cmp [edi+0x30],ecx
 jne pg_reject
 cmp dword ptr [edi+0x38],2
 jne pg_reject
 # Same conservative metadata restrictions as V13.
 mov eax,[ebx+0x154]
 cmp eax,[edi+0x154]
 jne pg_reject
 mov eax,[ebx+0x158]
 cmp eax,[edi+0x158]
 jne pg_reject
 mov eax,[ebx+0x8c]
 cmp eax,[edi+0x8c]
 jne pg_reject
 mov eax,[ebx+0x9c]
 cmp eax,[edi+0x9c]
 jne pg_reject
 mov [esp+8],edi
 mov eax,ecx
 call pp_capacity
 test eax,eax
 jz pg_reject
 # Convert only when the destination has a usable registered capacity.
 movsd xmm0,[eax]
 pxor xmm2,xmm2
 ucomisd xmm0,xmm2
 jbe pg_numeric
 mov edx,[eax+4]
 and edx,0x7ff00000
 cmp edx,0x7ff00000
 je pg_numeric
 mov edi,[esp]
 movapd xmm1,xmm3
 subsd xmm1,[edi+16]
 divsd xmm1,xmm0
 cmp dword ptr [esp+4],1
 je pg_add
 cmp dword ptr [esp+4],-1
 jne pg_numeric
 subsd xmm2,xmm1
 movapd xmm1,xmm2
pg_add:
 addsd xmm1,[edi+8]
 movsd [esp+16],xmm1
 mov eax,[esp+20]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pg_numeric
 mov dword ptr [esp+16],0x66666666
 mov dword ptr [esp+20],0xc0711266
 ucomisd xmm1,[esp+16]
 jb pg_numeric
 # No implicit chain of multiple conversions in one contact.
 mov eax,[edi]
 shl eax,6
 lea edx,[ebp+eax+0x504000]
 cmp dword ptr [esp+4],1
 jne pg_cool
 cmp dword ptr [edx],0
 je pg_prepare
 ucomisd xmm1,[edx+8]
 ja pg_reject
 jmp pg_prepare
pg_cool:
 cmp dword ptr [edx+32],0
 je pg_prepare
 ucomisd xmm1,[edx+40]
 jb pg_reject
pg_prepare:
 # Write scratch only. Both overrides must subsequently be reserved.
 mov eax,[esp+8]
 mov [esi+0xa0],eax
 movsd [esi+8],xmm1
 mov dword ptr [esi+0x80],0
 pxor xmm2,xmm2
 movsd [esi+0x88],xmm2
 mov eax,2
 jmp pg_done
pg_numeric:
 mov eax,7
 jmp pg_done
pg_reject:
 mov eax,5
pg_done:
 add esp,24
 pop edi
 pop ebx
 ret
pg_reject_direct:
 mov eax,5
 ret
.org 0x4000
# V19: a pair may charge one cross-class transition exactly to its latent limit.
# Transfer is committed before a zero-excess V15 replacement is requested.
# No factory call from a worker; failure to replace does not undo heat transfer.
# Cross conversion is restricted to explicitly submitted (batch=2) contacts.
# Scratch +a4 destination ID, +a8 source class, +ac destination class.
# +4c0 signed cap for A, +4c8 selected scratch on already-charged retry.
# ID zero capacity-table high DWORD is the cross-pair opt-in.
# int pair_cross_enable(int enabled)
pair_cross_enable:
 push ebp
 mov ebp,0x11223344
 call acquire
 xor eax,eax
 cmp dword ptr [ebp+72],0
 jne pc_enable_done
 mov edx,[esp+8]
 cmp edx,1
 ja pc_enable_done
 mov [ebp+0x904004],edx
 mov eax,1
pc_enable_done:
 call release
 pop ebp
 ret
v19_attempt_reset:
 mov dword ptr [ebp+0x4a0],0
 mov dword ptr [ebp+0x4b0],0
 mov dword ptr [ebp+0x4a4],0
 mov dword ptr [ebp+0x4b4],0
 jmp v19_attempt_resume
v19_reduce_gate:
 cmp eax,15
 jne pc_reduce_ordinary
 cmp dword ptr [esp+120],0
 je pc_reduce_fail
 dec dword ptr [esp+120]
 movsd xmm0,[ebp+0x4c0]
 movsd [esp+112],xmm0
 jmp pp_attempt
pc_reduce_fail:
 mov eax,5
 jmp pp_restore
pc_reduce_ordinary:
 cmp eax,5
 jne pp_restore
 jmp v19_reduce_resume
# Active rule EDI, sign EBX, scratch ESI, available E in XMM3.
# Caller pp_advance stores signed Q at [esp+4] on entry to this wrapper.
v19_convert:
 call pp_convert_gas
 cmp eax,5
 jne pc_return
 cmp dword ptr [ebp+0x904004],1
 jne pc_return
 cmp dword ptr [ebp+120],2
 jne pc_return
 push ebx
 push edi
 sub esp,32
 mov [esp],edi
 mov [esp+4],ebx
 # Locals +8/+12 source/dest classes, +16 target ID, +20 cell.
 mov eax,[esi]
 mov [esp+20],eax
 mov ecx,[ebp+80]
 mov edx,[ebp+84]
 lea edi,[ebp+0x400]
 cmp esi,edi
 je pc_coords
 cmp dword ptr [ebp+196],1
 je pc_y
 inc ecx
 jmp pc_coords
pc_y:
 inc edx
pc_coords:
 cmp dword ptr [eax],0x33445502
 je pc_liquid
 cmp dword ptr [eax],0x33445503
 jne pc_reject
 cmp [eax+0x20],ecx
 jne pc_reject
 cmp [eax+0x24],edx
 jne pc_reject
 mov dword ptr [esp+8],2
 jmp pc_world
pc_liquid:
 cmp [eax+0x18],ecx
 jne pc_reject
 cmp [eax+0x1c],edx
 jne pc_reject
 cmp dword ptr [eax+0x3c],0
 jne pc_reject
 mov dword ptr [esp+8],1
pc_world:
 mov eax,[ebp+160]
 test eax,eax
 jz pc_reject
 cmp dword ptr [eax],0x33445505
 jne pc_reject
 mov eax,[eax+0x458]
 test eax,eax
 jz pc_reject
 cmp dword ptr [eax],0x33445506
 jne pc_reject
 mov eax,[eax+0x53c]
 test eax,eax
 jz pc_reject
 mov ecx,[ebp+0x470]
 lea edx,[ebp+0x400]
 cmp esi,edx
 je pc_source_id
 mov ecx,[ebp+0x474]
pc_source_id:
 test ecx,ecx
 jz pc_reject
 cmp ecx,[eax+0x24]
 jae pc_reject
 imul ebx,ecx,0x290
 add ebx,[eax+0x18]
 mov edx,[esp+20]
 cmp [edx+0x14],ebx
 jne pc_reject
 cmp [ebx+0x30],ecx
 jne pc_reject
 mov ecx,[esp+8]
 cmp [ebx+0x38],ecx
 jne pc_reject
 cmp dword ptr [ebx+0x204],0
 jne pc_reject
 xor ecx,3
 mov [esp+12],ecx
 mov edi,[esp]
 mov edx,[edi]
 test edx,edx
 jz pc_reject
 cmp edx,65535
 ja pc_reject
 cmp edx,[eax+0x24]
 jae pc_reject
 mov [esp+16],edx
 imul edi,edx,0x290
 add edi,[eax+0x18]
 cmp [edi+0x30],edx
 jne pc_reject
 cmp [edi+0x38],ecx
 jne pc_reject
 cmp byte ptr [edi+0x8c],0
 jne pc_reject
 mov eax,edx
 call pp_capacity
 test eax,eax
 jz pc_reject
 movsd xmm0,[eax]
 pxor xmm2,xmm2
 ucomisd xmm0,xmm2
 jbe pc_reject
 mov edx,[eax+4]
 and edx,0x7ff00000
 cmp edx,0x7ff00000
 je pc_reject
 # Require positive latent heat and incoming energy in the active direction.
 mov edi,[esp]
 mov ebx,[esp+4]
 ucomisd xmm2,[edi+16]
 jae pc_reject
 movsd xmm4,[esp+44]
 cmp ebx,1
 jne pc_q_cool
 ucomisd xmm4,xmm2
 jbe pc_reject
 jmp pc_next_rule
pc_q_cool:
 cmp ebx,-1
 jne pc_reject
 ucomisd xmm4,xmm2
 jae pc_reject
pc_next_rule:
 # At zero excess, destination must not already cross its next threshold.
 mov eax,[esp+16]
 shl eax,6
 lea edx,[ebp+eax+0x504000]
 movsd xmm0,[edi+8]
 cmp ebx,1
 jne pc_next_cool
 cmp dword ptr [edx],0
 je pc_ready_check
 ucomisd xmm0,[edx+8]
 ja pc_reject
 jmp pc_ready_check
pc_next_cool:
 cmp dword ptr [edx+32],0
 je pc_ready_check
 ucomisd xmm0,[edx+40]
 jb pc_reject
pc_ready_check:
 # If a previous factory attempt failed, the charged original may still exist.
 # Request replacement with no additional debit from either endpoint.
 mov edx,[esi+4]
 cmp [edx+4],ebx
 jne pc_exact
 ucomisd xmm0,[edx+8]
 jne pc_exact
 movsd xmm1,[edx+0x303000]
 ucomisd xmm1,[edi+16]
 jne pc_exact
 mov eax,[esp+16]
 mov [esi+0xa4],eax
 mov eax,[esp+8]
 mov [esi+0xa8],eax
 mov eax,[esp+12]
 mov [esi+0xac],eax
 mov [ebp+0x4c8],esi
 mov eax,16
 jmp pc_done
pc_exact:
 # Exact completion in the current evaluation: stage the full latent state.
 ucomisd xmm3,[edi+16]
 jne pc_cap
 mov eax,[esp+16]
 mov [esi+0xa4],eax
 mov eax,[esp+8]
 mov [esi+0xa8],eax
 mov eax,[esp+12]
 mov [esi+0xac],eax
 movsd [esi+8],xmm0
 mov [esi+0x80],ebx
 movsd xmm1,[edi+16]
 movsd [esi+0x88],xmm1
 mov eax,2
 jmp pc_done
pc_cap:
 # Q_required = sign*(L-progress) - C*(T-threshold).
 # Re-run the two endpoints with the same reduced signed Q; never write here.
 movsd xmm5,[edi+16]
 cmp dword ptr [edx+4],0
 je pc_cap_sign
 subsd xmm5,[edx+0x303000]
pc_cap_sign:
 cmp ebx,1
 je pc_cap_sensible
 pxor xmm1,xmm1
 subsd xmm1,xmm5
 movapd xmm5,xmm1
pc_cap_sensible:
 movsd xmm1,[edx+8]
 subsd xmm1,[edi+8]
 mulsd xmm1,[edi+24]
 subsd xmm5,xmm1
 movsd [esp+24],xmm5
 mov eax,[esp+28]
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je pc_reject
 cmp ebx,1
 jne pc_cap_cool
 ucomisd xmm5,xmm2
 jbe pc_reject
 ucomisd xmm5,xmm4
 jae pc_reject
 jmp pc_cap_axis
pc_cap_cool:
 ucomisd xmm5,xmm2
 jae pc_reject
 ucomisd xmm5,xmm4
 jbe pc_reject
pc_cap_axis:
 lea eax,[ebp+0x400]
 cmp esi,eax
 je pc_cap_store
 subsd xmm2,xmm5
 movapd xmm5,xmm2
pc_cap_store:
 movsd [ebp+0x4c0],xmm5
 mov eax,15
 jmp pc_done
pc_reject:
 mov eax,5
pc_done:
 add esp,32
 pop edi
 pop ebx
pc_return:
 ret
# Gate before either record is reserved/written. Reject two cross-class
# completions in one contact, or a second in-place conversion with one cross.
v19_pair_gate:
 cmp eax,2
 jne v6_fail
 cmp dword ptr [ebp+0x478],1
 jne v19_pair_resume
 cmp dword ptr [ebp+0x4a4],0
 je pc_gate_b
 cmp dword ptr [ebp+0x4b4],0
 jne pc_gate_reject
 cmp dword ptr [ebp+0x4b0],0
 jne pc_gate_reject
 jmp v19_pair_resume
pc_gate_b:
 cmp dword ptr [ebp+0x4b4],0
 je v19_pair_resume
 cmp dword ptr [ebp+0x4a0],0
 je v19_pair_resume
pc_gate_reject:
 mov eax,5
 jmp v6_fail
# Called after pair commit (2) or already-ready retry (16), under side lock.
# Convert only a fully charged, current override; no further energy is taken.
v19_pair_finish:
 push eax
 cmp dword ptr [ebp+120],2
 jne pc_finish_fallback
 cmp eax,16
 je pc_finish_retry
 cmp eax,2
 jne pc_finish_fallback
 cmp dword ptr [ebp+0x478],1
 jne pc_finish_fallback
 lea esi,[ebp+0x400]
 cmp dword ptr [esi+0xa4],0
 jne pc_finish_select
 lea esi,[ebp+0x410]
 cmp dword ptr [esi+0xa4],0
 je pc_finish_fallback
 jmp pc_finish_select
pc_finish_retry:
 mov esi,[ebp+0x4c8]
 lea eax,[ebp+0x400]
 cmp esi,eax
 je pc_finish_select
 lea eax,[ebp+0x410]
 cmp esi,eax
 jne pc_finish_fallback
pc_finish_select:
 mov ebx,[esi]
 mov eax,ebx
 call pair_find
 test edx,edx
 jz pc_finish_fallback
 mov eax,[edx+4]
 cmp eax,1
 je pc_finish_dir
 cmp eax,-1
 jne pc_finish_fallback
pc_finish_dir:
 mov ecx,[ebp+0x470]
 lea edi,[ebp+0x400]
 cmp esi,edi
 je pc_finish_id
 mov ecx,[ebp+0x474]
pc_finish_id:
 test ecx,ecx
 jz pc_finish_fallback
 cmp ecx,65535
 ja pc_finish_fallback
 mov edi,[ebx+0x14]
 test edi,edi
 jz pc_finish_fallback
 cmp [edi+0x30],ecx
 jne pc_finish_fallback
 shl ecx,6
 lea edi,[ebp+ecx+0x504000]
 cmp eax,1
 je pc_finish_rule
 add edi,32
pc_finish_rule:
 mov ecx,[edi]
 test ecx,ecx
 jz pc_finish_fallback
 cmp ecx,[esi+0xa4]
 jne pc_finish_fallback
 mov eax,[edx+8]
 cmp eax,[edi+8]
 jne pc_finish_fallback
 mov eax,[edx+12]
 cmp eax,[edi+12]
 jne pc_finish_fallback
 mov eax,[edx+0x303000]
 cmp eax,[edi+16]
 jne pc_finish_fallback
 mov eax,[edx+0x303004]
 cmp eax,[edi+20]
 jne pc_finish_fallback
 # Save the source record across capacity/world resolution; nothing committed yet.
 push edx
 mov eax,ecx
 call pp_capacity
 test eax,eax
 jz pc_finish_stack_fail
 mov ecx,[eax]
 mov edx,[eax+4]
 mov [ebp+0x460],ecx
 mov [ebp+0x464],edx
 mov eax,[ebp+160]
 test eax,eax
 jz pc_finish_stack_fail
 cmp dword ptr [eax],0x33445505
 jne pc_finish_stack_fail
 mov eax,[eax+0x458]
 test eax,eax
 jz pc_finish_stack_fail
 cmp dword ptr [eax],0x33445506
 jne pc_finish_stack_fail
 mov [ebp+0x468],eax
 pop edx
 # Set V15 ticket to the selected charged cell, with zero excess energy.
 mov eax,[ebp+0x470]
 lea ecx,[ebp+0x400]
 cmp esi,ecx
 je pc_finish_coord_done
 mov eax,[ebp+0x474]
 cmp dword ptr [ebp+196],1
 je pc_finish_y
 inc dword ptr [ebp+80]
 jmp pc_finish_coord_done
pc_finish_y:
 inc dword ptr [ebp+84]
pc_finish_coord_done:
 mov [ebp+200],eax
 mov [ebp+204],eax
 mov eax,[esi+0xa4]
 mov [ebp+196],eax
 mov eax,[esi+0xa8]
 mov [ebp+144],eax
 mov eax,[esi+0xac]
 mov [ebp+148],eax
 mov [ebp+152],ebx
 mov [ebp+0x440],edx
 mov eax,[edx+4]
 mov [ebp+0x444],eax
 mov [ebp+232],eax
 mov eax,[edx+8]
 mov [ebp+0x448],eax
 mov [ebp+88],eax
 mov eax,[edx+12]
 mov [ebp+0x44c],eax
 mov [ebp+92],eax
 mov eax,[edx+0x303000]
 mov [ebp+0x450],eax
 mov eax,[edx+0x303004]
 mov [ebp+0x454],eax
 mov dword ptr [ebp+224],0
 mov dword ptr [ebp+228],0
 mov dword ptr [ebp+96],1
 mov dword ptr [ebp+100],1
 mov dword ptr [ebp+104],1
 mov dword ptr [ebp+108],0
 mov dword ptr [ebp+112],0
 mov dword ptr [ebp+116],0
 mov dword ptr [ebp+124],0
 mov dword ptr [ebp+128],0
 # Mark the single coordinate visited so no worker consumes this ticket.
 mov dword ptr [ebp+256],1
 mov dword ptr [ebp+120],4
 mov dword ptr [ebp+0x458],4
 mov dword ptr [ebp+76],9
 add esp,4
 ret
pc_finish_stack_fail:
 pop edx
pc_finish_fallback:
 pop eax
 cmp eax,16
 jne pc_finish_ordinary
 mov eax,5
pc_finish_ordinary:
 jmp pair_complete
# If the V15 replacement fails before insertion, distinguish the charged pair
# from a rejected transfer. Post-insertion uncertainty is still state 14.
v19_ca_finish:
 cmp dword ptr [ebp+120],4
 jne pc_ca_clear
 cmp eax,12
 je pc_ca_clear
 cmp eax,14
 je pc_ca_clear
 mov [ebp+124],eax
 mov eax,15
pc_ca_clear:
 mov dword ptr [ebp+152],0
 jmp v19_ca_resume
.org 0x4800
# Explicit preflight only: worker does not inspect the body. The owner visit
# already checked the ticket and scan slot. Defer the full read to world phase.
solid_preflight_visit:
 cmp dword ptr [ebp+0x458],2
 jne 0x24cd
 cmp eax,0x33445501
 jne 0x24cd
 cmp dword ptr [ebp+232],1
 jne 0x24cd
 mov eax,[ebx+0x48]
 cmp eax,[ebp+80]
 jne 0x24b3
 mov eax,[ebx+0x4c]
 cmp eax,[ebp+84]
 jne 0x24b3
 mov eax,[esp+12]
 test eax,eax
 jz 0x24cd
 cmp dword ptr [eax],0x33445505
 jne 0x24cd
 mov eax,[eax+0x458]
 test eax,eax
 jz 0x24cd
 cmp dword ptr [eax],0x33445506
 jne 0x24cd
 mov [ebp+0x468],eax
 mov dword ptr [ebp+144],3
 mov dword ptr [ebp+148],1
 mov dword ptr [ebp+0x458],4
 jmp 0x3d7
.org 0x48a0
sp_fixture_owner:
 # Restrict the initial fusion candidate to the no-enqueue body type.
 cmp [eax+0xc],edx
 jne 0x4c4b
 cmp [edx+0xb0],edi
 jne 0x4c4b
 cmp dword ptr [edx+8],0
 jne 0x4c4b
 mov eax,[edx+0x11c]
 jmp 0x4cb0
.org 0x4900
# ESI world, EBP storage. Preserve EBX (saved stack anchor) and EDI.
# Only mode 2 can publish class 3 in deferred mode 4.
solid_preflight_dispatch:
 cmp dword ptr [ebp+144],3
 jne 0x2c1d
 push ebx
 push edi
 call 0x219
 cmp dword ptr [ebp+72],1
 jne sp_release
 cmp dword ptr [ebp+76],9
 jne sp_release
 cmp dword ptr [ebp+0x458],4
 jne sp_release
 cmp esi,[ebp+0x468]
 jne sp_release
 cmp dword ptr [ebp+144],3
 jne sp_release
 call solid_preflight_check
 cmp eax,13
 jne sp_rejected
 inc dword ptr [ebp+108]
 jmp sp_publish
sp_rejected:
 inc dword ptr [ebp+116]
sp_publish:
 mov dword ptr [ebp+152],0
 mov dword ptr [ebp+0x458],0
 mov dword ptr [ebp+0x468],0
 mov dword ptr [ebp+104],0
 mov [ebp+72],eax
sp_release:
 call 0x226
 pop edi
 pop ebx
 ret
solid_preflight_check:
 call 0x2900
 test eax,eax
 jz sp_stale
 mov ebx,[eax]
 test ebx,ebx
 jz sp_stale
 cmp ebx,[ebp+152]
 jne sp_stale
 cmp dword ptr [ebx],0x33445501
 jne sp_stale
 mov eax,[ebx+0x48]
 cmp eax,[ebp+80]
 jne sp_stale
 mov eax,[ebx+0x4c]
 cmp eax,[ebp+84]
 jne sp_stale
 cmp dword ptr [ebp+232],1
 jne sp_no
 cmp dword ptr [ebp+148],1
 jne sp_no
 # Material table and proposal identity.
 mov eax,[esi+0x53c]
 test eax,eax
 jz sp_no
 mov ecx,[ebp+204]
 test ecx,ecx
 jz sp_no
 cmp ecx,[eax+0x24]
 jae sp_no
 imul ecx,ecx,0x290
 add ecx,[eax+0x18]
 cmp ecx,[ebx+0x14]
 jne sp_stale
 cmp dword ptr [ecx+0x38],3
 jne sp_no
 mov edx,[ecx+0x30]
 cmp edx,[ebp+204]
 jne sp_stale
 cmp byte ptr [ecx+0x1af],0
 jne sp_no
 cmp dword ptr [ecx+0x204],0
 jne sp_no
 mov edx,[ebp+196]
 test edx,edx
 jz sp_no
 cmp edx,[eax+0x24]
 jae sp_no
 imul edx,edx,0x290
 add edx,[eax+0x18]
 cmp dword ptr [edx+0x38],1
 jne sp_no
 mov eax,[edx+0x30]
 cmp eax,[ebp+196]
 jne sp_no
 cmp byte ptr [edx+0x8c],0
 jne sp_no
 # Same exact record as the preceding phase proposal.
 mov eax,ebx
 call pair_find
 test edx,edx
 jnz sp_record
 call 0x3dd
 test edx,edx
 jz sp_stale
sp_record:
 cmp edx,[ebp+0x440]
 jne sp_stale
 mov eax,[edx+4]
 cmp eax,[ebp+0x444]
 jne sp_stale
 mov ecx,[edx+8]
 cmp ecx,[ebp+0x448]
 jne sp_stale
 mov ecx,[edx+12]
 cmp ecx,[ebp+0x44c]
 jne sp_stale
 test eax,eax
 jz sp_no
 mov ecx,[edx+0x303000]
 cmp ecx,[ebp+0x450]
 jne sp_stale
 mov ecx,[edx+0x303004]
 cmp ecx,[ebp+0x454]
 jne sp_stale
 # Inactive physics and empty pending removal map. Conservative global
 # restriction deliberately avoids touching the tree while qualifying.
 .byte 0xe9
 .long sp_world_idle - . - 4
 nop
 test edi,edi
 jz sp_no
 test byte ptr [edi+0x191d4],2
 jnz sp_no
 cmp byte ptr [edi+0x191d8],0
 jne sp_no
 cmp byte ptr [edi+0x191d9],0
 jne sp_no
 cmp dword ptr [esi+0x5a0],0
 jne sp_no
 # World body vector: exact single occurrence; bound the scan.
 mov edx,[ebx+0x18]
 test edx,edx
 jz sp_no
 mov eax,[esi+0x560]
 mov ecx,[esi+0x564]
 test eax,eax
 jz sp_no
 sub ecx,eax
 jbe sp_no
 test ecx,3
 jnz sp_no
 cmp ecx,0x40000
 ja sp_no
 shr ecx,2
 push ebx
 xor ebx,ebx
sp_world_loop:
 cmp [eax],edx
 jne sp_world_next
 inc ebx
sp_world_next:
 add eax,4
 dec ecx
 jnz sp_world_loop
 cmp ebx,1
 pop ebx
 jne sp_no
 # Physics body list: bounded by native count, reject duplicates/cycles.
 mov eax,[edi+0x1922c]
 mov ecx,[edi+0x19234]
 test ecx,ecx
 jz sp_no
 cmp ecx,0x10000
 ja sp_no
 push ebx
 xor ebx,ebx
sp_phys_loop:
 test eax,eax
 jz sp_phys_bad
 cmp eax,edx
 jne sp_phys_next
 inc ebx
sp_phys_next:
 mov eax,[eax+0xb8]
 dec ecx
 jnz sp_phys_loop
 test eax,eax
 jnz sp_phys_bad
 cmp ebx,1
 pop ebx
 jne sp_no
 jmp sp_assoc
sp_phys_bad:
 pop ebx
 jmp sp_no
sp_assoc:
 # Only after both memberships have been established dereference body.
 .byte 0xe9
 .long sp_body_preconditions - . - 4
 nop
 test eax,eax
 jz sp_no
 mov ecx,[eax+4]
 test ecx,ecx
 jz sp_no
 mov eax,[eax+8]
 sub eax,ecx
 cmp eax,4
 jne sp_no
 cmp [ecx],ebx
 jne sp_no
 # Exclude all bodies referenced by the GridWorld connection vector.
 mov eax,[esi+0x578]
 mov ecx,[esi+0x57c]
 cmp ecx,eax
 je sp_ok
 jb sp_no
 test eax,eax
 jz sp_no
 sub ecx,eax
 cmp ecx,0x48000
 ja sp_no
sp_conn_loop:
 cmp ecx,0x48
 jb sp_no
 cmp [eax],edx
 je sp_no
 cmp [eax+4],edx
 je sp_no
 add eax,0x48
 sub ecx,0x48
 jnz sp_conn_loop
sp_ok:
 mov eax,13
 ret
sp_stale:
 mov eax,11
 ret
sp_no:
 mov eax,5
 ret
.org 0x4c60
sp_body_preconditions:
 # No linked joints or contacts; only one fixture, no fixture chain.
 cmp dword ptr [edx+0xc4],0
 jne 0x4c4b
 cmp dword ptr [edx+0xc8],0
 jne 0x4c4b
 cmp dword ptr [edx+0xc0],1
 jne 0x4c4b
 mov eax,[edx+0xbc]
 test eax,eax
 jz 0x4c4b
 cmp dword ptr [eax+8],0
 jne 0x4c4b
 .byte 0xe9
 .long sp_fixture_owner - . - 4
 nop
 .byte 0xe9
 .long sp_list_links - . - 4
.org 0x4cb0
sp_list_links:
 # Validate backlinks without dereferencing an unverified previous pointer.
 push ebx
 mov eax,[edi+0x1922c]
 mov ecx,[edi+0x19234]
 test ecx,ecx
 jz sp_links_bad
 cmp ecx,0x10000
 ja sp_links_bad
 xor ebx,ebx
sp_links_loop:
 test eax,eax
 jz sp_links_bad
 cmp [eax+0xb4],ebx
 jne sp_links_bad
 mov ebx,eax
 mov eax,[eax+0xb8]
 dec ecx
 jnz sp_links_loop
 test eax,eax
 jnz sp_links_bad
 pop ebx
 mov eax,[edx+0x11c]
 .byte 0xe9
 .long sp_identity - . - 4
sp_links_bad:
 pop ebx
 jmp 0x4c4b
.org 0x4d00
sp_identity:
 # EDX is the body already found in both current lists; EBX is the cell.
 mov eax,[edx+0x110]
 mov ecx,[edx+0x114]
 cmp eax,[ebx+0x38]
 jne sp_identity_no
 cmp ecx,[ebx+0x3c]
 jne sp_identity_no
 # Reject sentinel identities and bodies already marked as removed.
 mov eax,[edx+0x110]
 or eax,ecx
 jz sp_identity_no
 cmp dword ptr [edx+0x110],-1
 jne sp_identity_live
 cmp ecx,-1
 je sp_identity_no
sp_identity_live:
 cmp byte ptr [edx+0x119],0
 jne sp_identity_no
 mov eax,[edx+0x11c]
 test eax,eax
 jz sp_identity_no
 cmp [eax],edx
 jne sp_identity_no
 # Restrict duplicate logical IDs even if distinct pointers are registered.
 push ebx
 mov ecx,[edi+0x19234]
 test ecx,ecx
 jz sp_id_bad
 cmp ecx,0x10000
 ja sp_id_bad
 mov eax,[edi+0x1922c]
sp_id_loop:
 test eax,eax
 jz sp_id_bad
 cmp eax,edx
 je sp_id_next
 mov ebx,[eax+0x110]
 cmp ebx,[edx+0x110]
 jne sp_id_next
 mov ebx,[eax+0x114]
 cmp ebx,[edx+0x114]
 je sp_id_bad
sp_id_next:
 mov eax,[eax+0xb8]
 dec ecx
 jnz sp_id_loop
 test eax,eax
 jnz sp_id_bad
 pop ebx
 mov eax,[edx+0x11c]
 .byte 0xe9
 .long sp_listener_check - . - 4
sp_id_bad:
 pop ebx
sp_identity_no:
 jmp 0x4c4b
.org 0x4e00
sp_listener_check:
 # Require the expected callback subobject and a single known listener.
 mov eax,[esi+0x538]
 test eax,eax
 jz sp_listener_no
 add eax,4
 cmp eax,[edi+0x19254]
 jne sp_listener_no
 cmp dword ptr [eax],0x77889901
 jne sp_listener_no
 mov ecx,[eax+0x50018]
 test ecx,ecx
 jz sp_listener_no
 mov eax,[eax+0x5001c]
 sub eax,ecx
 cmp eax,4
 jne sp_listener_no
 mov eax,[ecx]
 test eax,eax
 jz sp_listener_no
 cmp eax,dword ptr [0x77889902]
 jne sp_listener_no
 cmp dword ptr [eax],0x77889903
 jne sp_listener_no
 # Listener map: header at +4, size +8. Read-only bounded lookup.
 mov ecx,[eax+8]
 test ecx,ecx
 jz sp_listener_no
 cmp ecx,64
 jbe sp_map_count
 mov ecx,64
sp_map_count:
 mov eax,[eax+4]
 test eax,eax
 jz sp_listener_no
 cmp byte ptr [eax+0xd],1
 jne sp_listener_no
 mov eax,[eax+4]
 push ebx
sp_map_loop:
 test eax,eax
 jz sp_map_bad
 cmp byte ptr [eax+0xd],0
 jne sp_map_bad
 mov ebx,[edx+0x114]
 cmp ebx,[eax+0x14]
 jb sp_map_left
 ja sp_map_right
 mov ebx,[edx+0x110]
 cmp ebx,[eax+0x10]
 jb sp_map_left
 ja sp_map_right
 cmp [eax+0x18],edx
 jne sp_map_bad
 pop ebx
 mov eax,[edx+0x11c]
 jmp 0x4bf0
sp_map_left:
 mov eax,[eax]
 jmp sp_map_next
sp_map_right:
 mov eax,[eax+8]
sp_map_next:
 dec ecx
 jnz sp_map_loop
sp_map_bad:
 pop ebx
sp_listener_no:
 jmp 0x4c4b
.org 0x4ed0
sp_world_idle:
 # The preceding physics job must have been joined and cleared by the owner.
 cmp dword ptr [esi+0x4f8],0
 jne 0x4c4b
 mov edi,[esi+0x530]
 jmp 0x4b10
.org 0x4f00
phase_retry_zero:
 # Only explicit zero-energy op 7; reservoir equilibrium remains a no-op.
 cmp dword ptr [ebp+76],7
 jne retry_noop
 cmp edx,edi
 jne retry_noop
 cmp [edx],ebx
 jne retry_noop
 mov eax,[ebx+0x14]
 test eax,eax
 jz retry_noop
 cmp dword ptr [eax+0x38],1
 je retry_direction
 cmp dword ptr [eax+0x38],2
 jne retry_noop
retry_direction:
 mov ecx,[edx+4]
 cmp ecx,1
 je retry_rule
 cmp ecx,-1
 jne retry_noop
 add esi,32
retry_rule:
 cmp dword ptr [esi],0
 je retry_noop
 mov eax,[edx+8]
 cmp eax,[esi+8]
 jne retry_noop
 mov eax,[edx+12]
 cmp eax,[esi+12]
 jne retry_noop
 mov eax,[edx+0x303000]
 cmp eax,[esi+16]
 jne retry_noop
 mov eax,[edx+0x303004]
 cmp eax,[esi+20]
 jne retry_noop
 and eax,0x7ff00000
 cmp eax,0x7ff00000
 je retry_noop
 movsd xmm1,[esi+16]
 pxor xmm0,xmm0
 ucomisd xmm1,xmm0
 jbe retry_noop
 # Fully charged: metadata only, exact ticket, signed excess zero.
 jmp phase_proposal
retry_noop:
 call phase_read
 jmp phase_noop_resume
.org 0x5000
