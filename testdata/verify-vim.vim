" Run by verify.sh after :colorscheme retrocrt; :cquit N names the failed check.
if get(g:, 'colors_name', '') !=# 'retrocrt' | cquit 2 | endif
if synIDattr(hlID('Normal'), 'bg#') !=# '#0a0e14' | cquit 3 | endif
if synIDattr(hlID('Directory'), 'fg#') !=# '#00d4c8' | cquit 4 | endif
if synIDattr(hlID('String'), 'fg#') !=# '#ffb020' | cquit 5 | endif
if synIDattr(hlID('Comment'), 'fg#') !=# '#5a6570' | cquit 6 | endif
if synIDattr(hlID('Function'), 'fg#') !=# '#40c070' | cquit 7 | endif
if synIDattr(hlID('Visual'), 'bg#') !=# '#1e3a4c' | cquit 8 | endif
if synIDattr(hlID('LineNr'), 'fg#') !=# '#5a6570' | cquit 9 | endif
if synIDattr(hlID('Search'), 'bg#') !=# '#ffb020' | cquit 10 | endif
if synIDattr(hlID('DiffAdd'), 'bg#') !=# '#122018' | cquit 11 | endif
if synIDattr(hlID('Pmenu'), 'bg#') !=# '#121820' | cquit 12 | endif
if synIDattr(hlID('Constant'), 'fg#') !=# '#e040a0' | cquit 13 | endif

" No group, Vim's own defaults included, may use a color outside the palette.
let s:pal = {}
for s:line in readfile($RETROCRT_PALETTE)
  let s:hex = matchstr(s:line, '^[A-Z_]\+=\zs#\x\{6}$')
  if s:hex !=# '' | let s:pal[s:hex] = 1 | endif
endfor
let s:off = []
let s:id = 1
while synIDattr(s:id, 'name') !=# ''
  if synIDtrans(s:id) == s:id
    for s:attr in ['fg#', 'bg#', 'sp#']
      let s:hex = tolower(synIDattr(s:id, s:attr, 'gui'))
      if s:hex =~# '^#' && !has_key(s:pal, s:hex)
        call add(s:off, synIDattr(s:id, 'name') . ' ' . s:attr . '=' . s:hex)
      endif
    endfor
  endif
  let s:id += 1
endwhile
if len(s:off)
  verbose echo 'outside the palette: ' . join(s:off, ', ')
  cquit 14
endif
qa
