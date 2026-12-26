" Run by verify.sh with dotfiles/vim/vimrc loaded; :cquit N names the failed
" check. Not with -es: there Vim rests on the command line, never in NORMAL.
if get(g:, 'colors_name', '') !=# 'retrocrt' | cquit 2 | endif
if !isdirectory(expand('~/.vim/undo')) | cquit 3 | endif
" A separator that lost its trailing space leaves a backslash in the bar.
if &statusline =~# '\\' || &statusline !~# ' CRT $' | cquit 4 | endif
" Esc must not wait for 'timeoutlen'.
if !&ttimeout || &ttimeoutlen > 100 | cquit 5 | endif

" :colorscheme clears every group; the bar has to come back.
colorscheme retrocrt
for s:group in ['RetroMode', 'RetroSep', 'RetroInfo', 'RetroDim', 'RetroRight']
  if synIDattr(hlID(s:group), 'fg#', 'gui') ==# '' | cquit 6 | endif
endfor

" In every mode the pill has the color the theme gives StatusLine and ModeMsg.
let s:seen = {}
function! s:Note() abort
  let l:label = trim(RetroMode())
  let s:seen[l:label] = [synIDattr(hlID('RetroMode'), 'bg#', 'gui'), synIDattr(hlID('StatusLine'), 'bg#', 'gui')]
endfunction
autocmd ModeChanged * call s:Note()
enew!
execute "normal! iabc\<Esc>"
execute "normal! vl\<Esc>"
execute "normal! gh\<Esc>"
execute "normal! 0Rx\<Esc>"
execute "normal! :let g:verify_cmd = 1\<CR>"
for s:label in ['NORMAL', 'INSERT', 'VISUAL', 'SELECT', 'REPLACE', 'CMD']
  if !has_key(s:seen, s:label)
    call writefile(['mode not seen: ' . s:label], $RETROCRT_LOG)
    cquit 7
  endif
  if s:seen[s:label][0] !=# s:seen[s:label][1]
    call writefile([s:label . ': pill ' . s:seen[s:label][0] . ', theme ' . s:seen[s:label][1]], $RETROCRT_LOG)
    cquit 8
  endif
endfor
qa!
