
" option: {
"   'confirm' : '1/0',
" }
function! ZFGitReset(...)
    let option = get(a:, 1, {})
    let confirm = get(option, 'confirm', 1)
    let curBranch = ZFGitGetCurBranch()
    if empty(curBranch)
        echo 'can not obtain current branch'
        return 0
    endif
    if confirm
        let hint = 'reset all to origin?'
        for change in ZFGitCmd('git status -s')
            let hint .= "\n    " . change
        endfor
        let hint .= "\n"
        let hint .= "\nenter `got it` to continue: "
        redraw
        call inputsave()
        let input = input(hint)
        call inputrestore()
        redraw
        if input != 'got it'
            echo 'canceled'
            return 0
        endif
    endif
    let result = ZFGitCmd(printf('git reset --hard origin/%s', curBranch))
    if v:shell_error != '0'
        echo result
        return 0
    endif
    echo printf('hard reset to: origin/%s', curBranch)
    return 1
endfunction
command! -nargs=0 -bang ZFGitReset :call ZFGitReset({'confirm' : (<q-bang> != '!')})

