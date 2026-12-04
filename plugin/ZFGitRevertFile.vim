
function! ZFGitRevertFile(file, ...)
    let commit = get(a:, 1, '')
    if empty(commit)
        let commit = 'HEAD^'
    endif
    let result = ZFGitCmd(printf('git restore --source=%s -- "%s"', commit, a:file))
    if v:shell_error != '0' && !empty(result)
        echo result
        return result
    else
        return ''
    endif
endfunction
command! -nargs=+ -complete=customlist,ZFGitCmdComplete_file ZFGitRevertFile :call ZFGitRevertFile(<f-args>)

