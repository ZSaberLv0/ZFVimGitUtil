
function! ZFGitRebase(baseBranch)
    if !exists(':Git')
        echo 'ZFGitRebase depends on tpope/vim-fugitive'
        return
    endif

    let targetInfo = ZFGitBranchPick(a:baseBranch, {
                \   'title' : 'choose branch to rebase to:',
                \ })
    if empty(targetInfo['branch'])
        echo 'canceled'
        return
    endif

    let branch = targetInfo['branch']
    if index(ZFGitGetAllLocalBranch(), branch) < 0
        let branch = 'origin/' . branch
    endif

    execute ':Git rebase -i ' . substitute(branch, ' ', '\\ ', 'g')
    if &filetype == 'gitrebase'
        augroup ZFGitRebase_augroup
            autocmd!
            autocmd BufWipeout <buffer> call ZF_GitRebaseFinish()
        augroup END
    endif
endfunction
function! ZF_GitRebaseFinish()
    if exists('*ZFJobTimerStart')
        call ZFJobTimerStart(200, function('ZF_GitRebaseFinishAction'))
    elseif exists('*timer_start')
        call timer_start(200, function('ZF_GitRebaseFinishAction'))
    else
        call ZF_GitRebaseFinishAction()
    endif
endfunction
function! ZF_GitRebaseFinishAction(...)
    silent ZFGitConflictOpen
endfunction
command! -nargs=* -complete=customlist,ZFGitCmdComplete_branch ZFGitRebase :call ZFGitRebase(<q-args>)

" option: {
"   'addAll' : '0/1, whether auto add all conflict as resolved',
" }
function! ZFGitRebaseContinue(...)
    if !exists(':Git')
        echo 'ZFGitRebase depends on tpope/vim-fugitive'
        return
    endif
    let option = get(a:, 1, {})
    let addAll = get(option, 'addAll', 0)
    if addAll
        silent call ZFGitConflictResolve({'confirm' : 0})
    endif
    execute ':Git rebase --continue'
endfunction
command! -nargs=0 -bang ZFGitRebaseContinue :call ZFGitRebaseContinue({'addAll' : (<q-bang> == '!')})

function! ZFGitRebaseAbort()
    if !exists(':Git')
        echo 'ZFGitRebase depends on tpope/vim-fugitive'
        return
    endif
    execute ':Git rebase --abort'
endfunction
command! -nargs=0 ZFGitRebaseAbort :call ZFGitRebaseAbort()

