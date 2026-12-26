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
function! s:Color(group, attr) abort
  return synIDattr(hlID(a:group), a:attr, 'gui')
endfunction
for s:group in ['RetroMode', 'RetroFile', 'RetroInfo', 'RetroRight']
  if s:Color(s:group, 'fg#') ==# '' | cquit 6 | endif
endfor

" As in tmux power, an arrow takes the color of the segment it closes, on the
" surface of the next one; the bar itself is BACKGROUND.
for [s:sep, s:from, s:to] in [
      \ ['RetroFileSep', s:Color('RetroFile', 'bg#'), s:Color('RetroInfo', 'bg#')],
      \ ['RetroInfoSep', s:Color('RetroInfo', 'bg#'), '#0a0e14'],
      \ ['RetroPosSep', s:Color('RetroFile', 'bg#'), '#0a0e14'],
      \ ['RetroRightSep', s:Color('RetroRight', 'bg#'), s:Color('RetroFile', 'bg#')]]
  if s:from ==# s:to || s:Color(s:sep, 'fg#') !=# s:from || s:Color(s:sep, 'bg#') !=# s:to
    call writefile(['arrow ' . s:sep . ' does not join its segments'], $RETROCRT_LOG)
    cquit 9
  endif
endfor

" The pill as drawn: a space on both sides of the label, then the arrow.
redraw!
let s:drawn = join(map(range(1, 9), 'screenstring(&lines - 1, v:val)'), '')
if s:drawn !=# " NORMAL \ue0b0"
  call writefile(['status line starts with "' . s:drawn . '"'], $RETROCRT_LOG)
  cquit 10
endif

" In every mode the pill has the color the theme gives StatusLine and ModeMsg.
let s:seen = {}
function! s:Note() abort
  let l:label = trim(RetroMode())
  let s:seen[l:label] = [s:Color('RetroMode', 'bg#'), s:Color('StatusLine', 'bg#'), s:Color('RetroModeSep', 'fg#')]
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
  if s:seen[s:label][0] !=# s:seen[s:label][2]
    call writefile([s:label . ': the arrow is not in the color of the pill'], $RETROCRT_LOG)
    cquit 9
  endif
  if s:seen[s:label][0] !=# s:seen[s:label][1]
    call writefile([s:label . ': pill ' . s:seen[s:label][0] . ', theme ' . s:seen[s:label][1]], $RETROCRT_LOG)
    cquit 8
  endif
endfor
qa!
